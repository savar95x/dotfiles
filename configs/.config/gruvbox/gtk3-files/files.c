/* Thunar and PCManFM, what no theme can set:
   - In a list, everything but the name (size, type, date) is dimmer than the name, like in Dolphin.
   - What is selected in a list has round corners. Files below each other are one block with thin lines in it.
   - The icons in the sidebar of Thunar line up with the headings.
   - The compact view has more room around every file.
   Loaded by their entries in ~/.local/share/applications, which "make files" writes. */
#include <gtk/gtk.h>

static PangoAttrList *dim;
static gboolean pcmanfm;
static void (*draw_text)(GtkCellRenderer *, cairo_t *, GtkWidget *, const GdkRectangle *, const GdkRectangle *, GtkCellRendererState);

static void draw(GtkCellRenderer *cell, cairo_t *cr, GtkWidget *widget, const GdkRectangle *all, const GdkRectangle *area, GtkCellRendererState state)
{
	/* a selected file is dark on blue, all of it */
	if (g_object_get_data(G_OBJECT(cell), "dim")) g_object_set(cell, "attributes", state & GTK_CELL_RENDERER_SELECTED ? NULL : dim, NULL);
	draw_text(cell, cr, widget, all, area, state);
}

/* a row is painted column by column, so a theme would round every column. This takes the four corners off again */
static gboolean round_corners(GtkWidget *widget, cairo_t *cr, gpointer data)
{
	const double r = 4;
	GtkTreeView *view = GTK_TREE_VIEW(widget);
	if (!gtk_cairo_should_draw_window(cr, gtk_tree_view_get_bin_window(view))) return FALSE;
	GdkRGBA under;
	if (!gtk_style_context_lookup_color(gtk_widget_get_style_context(widget), "view_bg_color", &under)) return FALSE;
	GtkTreePath *first, *last;
	if (!gtk_tree_view_get_visible_range(view, &first, &last)) return FALSE;
	gdk_cairo_set_source_rgba(cr, &under);
	for (GtkTreePath *path = first; gtk_tree_path_compare(path, last) <= 0; gtk_tree_path_next(path)) {
		if (!gtk_tree_selection_path_is_selected(gtk_tree_view_get_selection(view), path)) continue;
		GdkRectangle row;
		int top, width = gdk_window_get_width(gtk_tree_view_get_bin_window(view)), left;
		gtk_tree_view_get_background_area(view, path, NULL, &row);
		gtk_tree_view_convert_bin_window_to_widget_coords(view, 0, row.y, &left, &top);
		gboolean next[2] = {FALSE, FALSE}; /* above and below */
		GtkTreePath *other = gtk_tree_path_copy(path);
		if (gtk_tree_path_prev(other)) next[0] = gtk_tree_selection_path_is_selected(gtk_tree_view_get_selection(view), other), gtk_tree_path_next(other);
		gtk_tree_path_next(other);
		next[1] = gtk_tree_selection_path_is_selected(gtk_tree_view_get_selection(view), other);
		gtk_tree_path_free(other);
		if (next[1]) {
			cairo_save(cr);
			cairo_set_source_rgba(cr, 0.11, 0.11, 0.11, 0.15);
			cairo_rectangle(cr, left + 10, top + row.height - 1, width - 20, 1);
			cairo_fill(cr);
			cairo_restore(cr);
		}
		for (int corner = 0; corner < 4; corner++) {
			if (next[corner / 2]) continue;
			cairo_save(cr);
			cairo_translate(cr, left + (corner & 1 ? width : 0), top + (corner & 2 ? row.height : 0));
			cairo_scale(cr, corner & 1 ? -1 : 1, corner & 2 ? -1 : 1);
			cairo_move_to(cr, 0, 0);
			cairo_line_to(cr, r, 0);
			cairo_arc_negative(cr, r, r, r, -G_PI_2, -G_PI);
			cairo_close_path(cr);
			cairo_fill(cr);
			cairo_restore(cr);
		}
	}
	gtk_tree_path_free(first);
	gtk_tree_path_free(last);
	return FALSE;
}

static void columns_of_files(GtkTreeView *view)
{
	if (g_object_get_data(G_OBJECT(view), "files")) return;
	g_object_set_data(G_OBJECT(view), "files", GINT_TO_POINTER(1));
	g_signal_connect_after(view, "draw", G_CALLBACK(round_corners), NULL);
	g_signal_connect_swapped(gtk_tree_view_get_selection(view), "changed", G_CALLBACK(gtk_widget_queue_draw), view);
	/* the name Thunar has for it, see gtk3.css */
	GtkWidget *around = gtk_widget_get_parent(GTK_WIDGET(view));
	if (pcmanfm && GTK_IS_SCROLLED_WINDOW(around)) gtk_style_context_add_class(gtk_widget_get_style_context(around), "standard-view");

	GList *columns = gtk_tree_view_get_columns(view);
	for (GList *c = columns; c; c = c->next) {
		GList *cells = gtk_cell_layout_get_cells(GTK_CELL_LAYOUT(c->data));
		/* the name is the one with an icon */
		gboolean name = FALSE;
		for (GList *i = cells; i; i = i->next) name |= !GTK_IS_CELL_RENDERER_TEXT(i->data);
		for (GList *i = cells; i; i = i->next) {
			if (!name) g_object_set_data(i->data, "dim", GINT_TO_POINTER(1));
			/* Thunar gets this from gtk3.css, but PCManFM comes with its own */
			if (pcmanfm && GTK_IS_CELL_RENDERER_TEXT(i->data)) g_object_set(i->data, "ypad", 3, "xpad", name ? 4 : 7, NULL);
		}
		g_list_free(cells);
	}
	g_list_free(columns);
}

/* icons right below the headings, and further from their names */
static void thunar_sidebar(GtkTreeView *view)
{
	GList *columns = gtk_tree_view_get_columns(view);
	for (GList *c = columns; c; c = c->next) {
		GList *cells = gtk_cell_layout_get_cells(GTK_CELL_LAYOUT(c->data));
		for (GList *i = cells; i; i = i->next) {
			if (g_strcmp0(G_OBJECT_TYPE_NAME(i->data), "ThunarShortcutsIconRenderer")) continue;
			if (i->prev && GTK_IS_CELL_RENDERER_TEXT(i->prev->data)) g_object_set(i->prev->data, "xpad", 2, NULL);
			if (i->next && GTK_IS_CELL_RENDERER_TEXT(i->next->data)) g_object_set(i->next->data, "xpad", 6, NULL);
		}
		g_list_free(cells);
	}
	g_list_free(columns);
}

static void more_room(GtkWidget *view)
{
	GObjectClass *class = G_OBJECT_GET_CLASS(view);
	int spacing = 0, mode = 0;
	if (!g_object_class_find_property(class, "layout-mode") || !g_object_class_find_property(class, "row-spacing")) return;
	g_object_get(view, "layout-mode", &mode, "row-spacing", &spacing, NULL);
	if (mode == 1) g_object_set(view, "row-spacing", 6, "column-spacing", 18, "margin", 10, NULL);
}

static gboolean shown(GSignalInvocationHint *hint, guint n, const GValue *values, gpointer data)
{
	GtkWidget *widget = g_value_get_object(values);
	if (pcmanfm && GTK_IS_WINDOW(widget)) gtk_style_context_add_class(gtk_widget_get_style_context(widget), "pcmanfm");
	/* the sidebars are lists too, without names above the columns */
	if (GTK_IS_TREE_VIEW(widget) && gtk_tree_view_get_headers_visible(GTK_TREE_VIEW(widget))) columns_of_files(GTK_TREE_VIEW(widget));
	else if (!g_strcmp0(G_OBJECT_TYPE_NAME(widget), "ThunarShortcutsView")) thunar_sidebar(GTK_TREE_VIEW(widget));
	else if (g_str_has_suffix(G_OBJECT_TYPE_NAME(widget), "IconView")) more_room(widget);
	return TRUE;
}

G_MODULE_EXPORT void gtk_module_init(int *argc, char ***argv)
{
	const char *app = g_get_prgname();
	if (!app || (g_ascii_strcasecmp(app, "thunar") && g_ascii_strcasecmp(app, "pcmanfm"))) return;
	g_unsetenv("GTK_MODULES"); /* not for the apps they open files in */
	pcmanfm = !g_ascii_strcasecmp(app, "pcmanfm");
	dim = pango_attr_list_new();
	pango_attr_list_insert(dim, pango_attr_foreground_new(0x9c9c, 0x9595, 0x8b8b));
	GtkCellRendererClass *text = g_type_class_ref(GTK_TYPE_CELL_RENDERER_TEXT);
	draw_text = text->render;
	text->render = draw;
	g_type_class_ref(GTK_TYPE_WIDGET);
	g_signal_add_emission_hook(g_signal_lookup("map", GTK_TYPE_WIDGET), 0, shown, NULL, NULL);
}
