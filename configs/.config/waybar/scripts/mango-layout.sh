#!/usr/bin/env bash

# The symbols are monospace. <tt> would do that in Fragment Mono, which has no medium and looks thin in the bar
font="Geist Mono Medium 16px"

# Stream all-monitors directly into jq and deduplicate consecutive identical outputs
mmsg watch all-monitors 2>/dev/null | jq --unbuffered -rc --arg font "$font" '
    def mono: "<span font=\"\($font)\">\(.)</span>";

    # Select the active monitor (fallback to the first monitor)
    (.monitors | map(select(.active == true))[0] // .monitors[0]) as $mon |

    # Get current layout symbol
    ($mon.layout_symbol // "T") as $sym |

    # Sum client_count across all currently active tags on this monitor
    ([ $mon.tags[]? | select(.is_active == true) | .client_count ] | add // 0) as $n |

    # Map symbol to desired format (Monospace symbols + Geist numbers)
    (
        if $sym == "T" then ("[ ]=" | mono)
        elif $sym == "S" then
            if $n == 0 then "\("=" | mono) S \("=" | mono)" else "\("=" | mono) \($n) \("=" | mono)" end
        elif $sym == "M" then
            if $n == 0 then "\("[" | mono) M \("]" | mono)" else "\("[" | mono) \($n) \("]" | mono)" end
        else ($sym | mono) end
    ) as $text |

    {
        text: $text,
        class: $sym,
        tooltip: "Layout: \($sym) (\($n) active clients)"
    }
' | awk '!seen[$0]++ { print; fflush(); delete seen; seen[$0]=1 }'
