// wcolor: xcolor for Wayland. Prints the colour of the pixel you click, as #RRGGBB.
//
// Left click picks, any other button cancels, scrolling zooms.
//
// Like in xcolor, the lens is the mouse cursor itself. Screenshots leave the cursor out, so the
// screen under it can be read again and again while everything stays live. An invisible surface
// over each screen catches the mouse. It never asks for the keyboard, so shortcuts and typing
// go where they always do.
#define _GNU_SOURCE
#include <linux/input-event-codes.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <unistd.h>
#include <wayland-client.h>

#include "viewporter.h"
#define namespace name_space // a C++ word, but the protocol uses it
#include "wlr-layer-shell-unstable-v1.h"
#undef namespace
#include "wlr-screencopy-unstable-v1.h"

#define LENS 255   // odd, so there is a middle. Hardware cursors stop at 256, and a bigger one would
#define BUFFER 256 // be drawn into the screen, where the lens would see itself
#define ZOOM_MIN 5 // zooms are odd too: screen pixels are drawn this big
#define ZOOM_MAX 41

struct buffer {
	struct wl_buffer *wl;
	uint32_t *data;
	size_t size;
	bool busy;
};

struct output {
	struct wl_output *wl;
	int scale, width, height; // width and height in the units the mouse uses
	struct wl_surface *surface;
	struct wp_viewport *viewport;
	struct zwlr_layer_surface_v1 *layer;
	struct output *next;
};

static struct wl_display *display;
static struct wl_compositor *compositor;
static struct wl_shm *shm;
static struct wl_seat *seat;
static struct wl_pointer *pointer;
static struct wp_viewporter *viewporter;
static struct zwlr_layer_shell_v1 *layer_shell;
static struct zwlr_screencopy_manager_v1 *screencopy;
static struct output *outputs, *current; // current: where the mouse is

static struct wl_surface *cursor;
static struct buffer lenses[3], blank;
static double mouse_x, mouse_y;
static int zoom = 9;
static bool clicked;

// The screenshot being taken: a small box around the mouse
static struct {
	struct zwlr_screencopy_frame_v1 *frame;
	struct output *output;
	struct buffer buffer;
	uint32_t format;
	int width, height, stride;
	int x, y, box_width; // the box, in mouse units
	double mouse_x, mouse_y;
	bool upside_down, final;
	int failures;
} shot;

static void die(const char *why) {
	fprintf(stderr, "wcolor: %s\n", why);
	exit(1);
}

static void released(void *data, struct wl_buffer *wl) { ((struct buffer *)data)->busy = false; }
static const struct wl_buffer_listener buffer_listener = {released};

static void make_buffer(struct buffer *b, int width, int height, int stride, uint32_t format) {
	b->size = (size_t)stride * height;
	b->busy = false;
	int fd = memfd_create("wcolor", MFD_CLOEXEC);
	if (fd < 0 || ftruncate(fd, b->size) < 0) die("no memory for a buffer");
	b->data = mmap(NULL, b->size, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
	if (b->data == MAP_FAILED) die("no memory for a buffer");
	struct wl_shm_pool *pool = wl_shm_create_pool(shm, fd, b->size);
	b->wl = wl_shm_pool_create_buffer(pool, 0, width, height, stride, format);
	wl_buffer_add_listener(b->wl, &buffer_listener, b);
	wl_shm_pool_destroy(pool);
	close(fd);
}

// --- colours, all 0xAARRGGBB ---

// The pixel of the screenshot at x, y. Transparent outside it, which is past the screen's edge
static uint32_t shot_pixel(int x, int y) {
	if (x < 0 || y < 0 || x >= shot.width || y >= shot.height) return 0;
	if (shot.upside_down) y = shot.height - 1 - y;
	uint32_t p = *(uint32_t *)((char *)shot.buffer.data + (size_t)y * shot.stride + (size_t)x * 4);
	uint32_t a = p >> 16 & 0xff, b = p >> 8 & 0xff, c = p & 0xff;
	switch (shot.format) {
		case WL_SHM_FORMAT_ABGR8888:
		case WL_SHM_FORMAT_XBGR8888: return 0xffu << 24 | c << 16 | b << 8 | a;
		case WL_SHM_FORMAT_ARGB2101010:
		case WL_SHM_FORMAT_XRGB2101010:
		case WL_SHM_FORMAT_ABGR2101010:
		case WL_SHM_FORMAT_XBGR2101010:
			a = ((p >> 20 & 0x3ff) * 255 + 511) / 1023;
			b = ((p >> 10 & 0x3ff) * 255 + 511) / 1023;
			c = ((p & 0x3ff) * 255 + 511) / 1023;
			if (shot.format == WL_SHM_FORMAT_ABGR2101010 || shot.format == WL_SHM_FORMAT_XBGR2101010)
				return 0xffu << 24 | c << 16 | b << 8 | a;
	}
	return 0xffu << 24 | a << 16 | b << 8 | c;
}

static bool known(uint32_t format) {
	switch (format) {
		case WL_SHM_FORMAT_ARGB8888:
		case WL_SHM_FORMAT_XRGB8888:
		case WL_SHM_FORMAT_ABGR8888:
		case WL_SHM_FORMAT_XBGR8888:
		case WL_SHM_FORMAT_ARGB2101010:
		case WL_SHM_FORMAT_XRGB2101010:
		case WL_SHM_FORMAT_ABGR2101010:
		case WL_SHM_FORMAT_XBGR2101010: return true;
	}
	return false;
}

static bool dark(uint32_t c) { return (c >> 16 & 0xff) + (c >> 8 & 0xff) + (c & 0xff) < 383; }
static uint32_t outline(uint32_t c) { return dark(c) ? 0xffffffff : 0xff000000; }

static uint32_t grid(uint32_t c) { // a fifth of the way to white or black
	uint32_t to = dark(c) ? 255 : 0, out = 0xff;
	for (int shift = 16; shift >= 0; shift -= 8) out = out << 8 | ((c >> shift & 0xff) * 4 + to) / 5;
	return out;
}

// --- the lens ---

// The screenshot's pixel under the mouse. It can have more pixels than mouse units on a scaled screen
static void middle(int *x, int *y) {
	double ratio = (double)shot.width / shot.box_width;
	*x = (shot.mouse_x - shot.x) * ratio;
	*y = (shot.mouse_y - shot.y) * ratio;
}

static void draw_lens(void) {
	struct buffer *b = NULL;
	for (int i = 0; i < 3; i++)
		if (!lenses[i].busy) b = &lenses[i];
	if (!b) return;

	int mx, my, half = LENS / 2, start = half - zoom / 2; // start: where the middle square begins
	middle(&mx, &my);
	memset(b->data, 0, b->size);
	for (int y = 0; y < LENS; y++) {
		for (int x = 0; x < LENS; x++) {
			int from_middle = (x - half) * (x - half) + (y - half) * (y - half);
			if (from_middle >= half * half) continue;
			// counted from far to the left and above, so the division never sees a negative number
			int across = x - start + zoom * LENS, down = y - start + zoom * LENS;
			uint32_t c = shot_pixel(mx + across / zoom - LENS, my + down / zoom - LENS);
			if (!c) c = 0xff000000;
			if (from_middle >= (half - 1) * (half - 1))
				c = outline(c);
			else if (across % zoom == 0 || down % zoom == 0) {
				bool around_middle = x >= start && x <= start + zoom && y >= start && y <= start + zoom;
				c = around_middle ? outline(shot_pixel(mx, my)) : grid(c);
			}
			b->data[y * BUFFER + x] = c;
		}
	}
	b->busy = true;
	// on a scaled screen the lens stays 255 real pixels
	wl_surface_set_buffer_scale(cursor, BUFFER % shot.output->scale ? 1 : shot.output->scale);
	wl_surface_attach(cursor, b->wl, 0, 0);
	wl_surface_damage_buffer(cursor, 0, 0, BUFFER, BUFFER);
	wl_surface_commit(cursor);
}

// --- screenshots, one after the other for as long as this runs ---

static const struct zwlr_screencopy_frame_v1_listener frame_listener;

static void take_shot(void) {
	if (shot.frame || !current || !current->width) return;
	int reach = LENS / zoom / 2 + 2; // how far around the mouse the lens can see
	int x = mouse_x, y = mouse_y;
	int left = x - reach < 0 ? 0 : x - reach, top = y - reach < 0 ? 0 : y - reach;
	int right = x + reach + 1 > current->width ? current->width : x + reach + 1;
	int bottom = y + reach + 1 > current->height ? current->height : y + reach + 1;
	if (right <= left || bottom <= top) return;

	shot.output = current;
	shot.mouse_x = mouse_x;
	shot.mouse_y = mouse_y;
	shot.x = left;
	shot.y = top;
	shot.box_width = right - left;
	shot.upside_down = false;
	shot.final = clicked;
	shot.frame = zwlr_screencopy_manager_v1_capture_output_region(screencopy, 0, current->wl, left, top,
		right - left, bottom - top);
	zwlr_screencopy_frame_v1_add_listener(shot.frame, &frame_listener, NULL);
}

static void end_shot(void) {
	zwlr_screencopy_frame_v1_destroy(shot.frame);
	shot.frame = NULL;
	take_shot();
}

static void frame_buffer(void *data, struct zwlr_screencopy_frame_v1 *frame, uint32_t format, uint32_t width,
	uint32_t height, uint32_t stride) {
	if (!known(format)) die("the screen uses a pixel format this does not know");
	if (!shot.buffer.wl || shot.format != format || shot.width != (int)width || shot.height != (int)height ||
		shot.stride != (int)stride) {
		if (shot.buffer.wl) {
			wl_buffer_destroy(shot.buffer.wl);
			munmap(shot.buffer.data, shot.buffer.size);
		}
		make_buffer(&shot.buffer, width, height, stride, format);
		shot.format = format;
		shot.width = width;
		shot.height = height;
		shot.stride = stride;
	}
	zwlr_screencopy_frame_v1_copy(frame, shot.buffer.wl);
}

static void frame_flags(void *data, struct zwlr_screencopy_frame_v1 *frame, uint32_t flags) {
	shot.upside_down = flags & ZWLR_SCREENCOPY_FRAME_V1_FLAGS_Y_INVERT;
}

static void frame_ready(void *data, struct zwlr_screencopy_frame_v1 *frame, uint32_t hi, uint32_t lo, uint32_t ns) {
	shot.failures = 0;
	if (shot.final) {
		int x, y;
		middle(&x, &y);
		printf("#%06X\n", shot_pixel(x, y) & 0xffffff);
		exit(0);
	}
	draw_lens();
	end_shot();
}

static void frame_failed(void *data, struct zwlr_screencopy_frame_v1 *frame) {
	if (++shot.failures > 20) die("cannot read the screen");
	end_shot();
}

static const struct zwlr_screencopy_frame_v1_listener frame_listener = {
	.buffer = frame_buffer,
	.flags = frame_flags,
	.ready = frame_ready,
	.failed = frame_failed,
};

// --- the mouse ---

static void pointer_enter(void *data, struct wl_pointer *p, uint32_t serial, struct wl_surface *surface,
	wl_fixed_t x, wl_fixed_t y) {
	for (struct output *o = outputs; o; o = o->next)
		if (o->surface == surface && !clicked) {
			current = o;
			mouse_x = wl_fixed_to_double(x);
			mouse_y = wl_fixed_to_double(y);
		}
	int scale = current && BUFFER % current->scale == 0 ? current->scale : 1;
	wl_pointer_set_cursor(p, serial, cursor, LENS / 2 / scale, LENS / 2 / scale);
	take_shot();
}

static void pointer_leave(void *data, struct wl_pointer *p, uint32_t serial, struct wl_surface *surface) {}

static void pointer_motion(void *data, struct wl_pointer *p, uint32_t time, wl_fixed_t x, wl_fixed_t y) {
	if (clicked) return;
	mouse_x = wl_fixed_to_double(x);
	mouse_y = wl_fixed_to_double(y);
	take_shot();
}

static void pointer_button(void *data, struct wl_pointer *p, uint32_t serial, uint32_t time, uint32_t button,
	uint32_t state) {
	if (state != WL_POINTER_BUTTON_STATE_PRESSED) return;
	if (button != BTN_LEFT) exit(1);
	clicked = true; // the next screenshot has the answer
	take_shot();
}

static void pointer_axis(void *data, struct wl_pointer *p, uint32_t time, uint32_t axis, wl_fixed_t value) {
	static double scrolled; // a touchpad sends many small steps, a wheel about 15 at once
	if (axis != WL_POINTER_AXIS_VERTICAL_SCROLL) return;
	scrolled += wl_fixed_to_double(value);
	for (; scrolled <= -10; scrolled += 15)
		if (zoom < ZOOM_MAX) zoom += 2;
	for (; scrolled >= 10; scrolled -= 15)
		if (zoom > ZOOM_MIN) zoom -= 2;
}

static const struct wl_pointer_listener pointer_listener = {
	.enter = pointer_enter,
	.leave = pointer_leave,
	.motion = pointer_motion,
	.button = pointer_button,
	.axis = pointer_axis,
};

static void seat_capabilities(void *data, struct wl_seat *s, uint32_t capabilities) {
	bool there = capabilities & WL_SEAT_CAPABILITY_POINTER;
	if (there && !pointer) {
		pointer = wl_seat_get_pointer(s);
		wl_pointer_add_listener(pointer, &pointer_listener, NULL);
	} else if (!there && pointer) { // unplugged; it may come back
		wl_pointer_destroy(pointer);
		pointer = NULL;
	}
}
static const struct wl_seat_listener seat_listener = {.capabilities = seat_capabilities};

// --- the invisible surfaces ---

static void layer_configure(void *data, struct zwlr_layer_surface_v1 *layer, uint32_t serial, uint32_t width,
	uint32_t height) {
	struct output *o = data;
	o->width = width;
	o->height = height;
	zwlr_layer_surface_v1_ack_configure(layer, serial);
	wp_viewport_set_destination(o->viewport, width, height); // one clear pixel, stretched
	wl_surface_attach(o->surface, blank.wl, 0, 0);
	wl_surface_damage_buffer(o->surface, 0, 0, 1, 1);
	wl_surface_commit(o->surface);
}
static void layer_closed(void *data, struct zwlr_layer_surface_v1 *layer) { exit(1); }
static const struct zwlr_layer_surface_v1_listener layer_listener = {layer_configure, layer_closed};

static void cover(struct output *o) {
	o->surface = wl_compositor_create_surface(compositor);
	o->viewport = wp_viewporter_get_viewport(viewporter, o->surface);
	// named like slurp's, so the compositor's rules for that (no animation, no blur) count here too
	o->layer = zwlr_layer_shell_v1_get_layer_surface(layer_shell, o->surface, o->wl,
		ZWLR_LAYER_SHELL_V1_LAYER_OVERLAY, "selection");
	zwlr_layer_surface_v1_add_listener(o->layer, &layer_listener, o);
	zwlr_layer_surface_v1_set_anchor(o->layer,
		ZWLR_LAYER_SURFACE_V1_ANCHOR_TOP | ZWLR_LAYER_SURFACE_V1_ANCHOR_BOTTOM |
		ZWLR_LAYER_SURFACE_V1_ANCHOR_LEFT | ZWLR_LAYER_SURFACE_V1_ANCHOR_RIGHT);
	zwlr_layer_surface_v1_set_exclusive_zone(o->layer, -1);
	zwlr_layer_surface_v1_set_keyboard_interactivity(o->layer, 0);
	wl_surface_commit(o->surface);
}

// --- start ---

static void output_geometry(void *data, struct wl_output *o, int32_t x, int32_t y, int32_t w, int32_t h, int32_t sub,
	const char *make, const char *model, int32_t transform) {}
static void output_mode(void *data, struct wl_output *o, uint32_t flags, int32_t w, int32_t h, int32_t refresh) {}
static void output_done(void *data, struct wl_output *o) {}
static void output_scale(void *data, struct wl_output *o, int32_t scale) { ((struct output *)data)->scale = scale; }
static const struct wl_output_listener output_listener = {
	.geometry = output_geometry,
	.mode = output_mode,
	.done = output_done,
	.scale = output_scale,
};

static void global(void *data, struct wl_registry *registry, uint32_t name, const char *interface, uint32_t version) {
#define IS(wanted) (strcmp(interface, wanted.name) == 0)
#define BIND(wanted, v) wl_registry_bind(registry, name, &wanted, v)
	if (IS(wl_compositor_interface)) compositor = BIND(wl_compositor_interface, 4);
	else if (IS(wl_shm_interface)) shm = BIND(wl_shm_interface, 1);
	else if (IS(wp_viewporter_interface)) viewporter = BIND(wp_viewporter_interface, 1);
	else if (IS(zwlr_layer_shell_v1_interface)) layer_shell = BIND(zwlr_layer_shell_v1_interface, 1);
	else if (IS(zwlr_screencopy_manager_v1_interface)) screencopy = BIND(zwlr_screencopy_manager_v1_interface, 1);
	else if (IS(wl_seat_interface) && !seat) {
		seat = BIND(wl_seat_interface, 1);
		wl_seat_add_listener(seat, &seat_listener, NULL);
	} else if (IS(wl_output_interface)) {
		struct output *o = calloc(1, sizeof *o);
		if (!o) die("no memory");
		o->scale = 1;
		o->wl = BIND(wl_output_interface, 2);
		o->next = outputs;
		outputs = o;
		wl_output_add_listener(o->wl, &output_listener, o);
	}
}
static void global_remove(void *data, struct wl_registry *registry, uint32_t name) {}
static const struct wl_registry_listener registry_listener = {global, global_remove};

int main(void) {
	display = wl_display_connect(NULL);
	if (!display) die("no Wayland here");
	wl_registry_add_listener(wl_display_get_registry(display), &registry_listener, NULL);
	wl_display_roundtrip(display);
	if (!compositor || !shm || !seat || !outputs || !viewporter || !layer_shell || !screencopy)
		die("the compositor lacks something this needs (layer-shell, screencopy or viewporter)");

	for (int i = 0; i < 3; i++) make_buffer(&lenses[i], BUFFER, BUFFER, BUFFER * 4, WL_SHM_FORMAT_ARGB8888);
	make_buffer(&blank, 1, 1, 4, WL_SHM_FORMAT_ARGB8888);
	cursor = wl_compositor_create_surface(compositor);
	wl_display_roundtrip(display); // the scale of each screen
	for (struct output *o = outputs; o; o = o->next) cover(o);

	while (wl_display_dispatch(display) != -1) {}
	die("lost the connection to the compositor");
}
