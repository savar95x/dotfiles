#!/bin/bash

BATTERY=$(ls /sys/class/power_supply/ | grep -i 'bat' | head -n 1)

if [ -n "$BATTERY" ]; then
    CAPACITY=$(cat /sys/class/power_supply/$BATTERY/capacity)
    STATUS=$(cat /sys/class/power_supply/$BATTERY/status)
else
    CAPACITY=0
    STATUS="Unknown"
fi

CAPACITY=${CAPACITY:-0}

FILL="#ebdbb2"
OUTLINE="#7c7265" # dimmer than the fill, so the two stay apart when nearly full
TRACK="#2c2c2c"
GAP="" # cut out of the body around the bolt, so the bar shows through, lit or not

# 20px inside the outline. Whole pixels keep the edge crisp, and 2px stay visible when nearly empty.
# A 1px sliver at the end looks like a glitch, so that counts as full (from 93%).
FILL_WIDTH=$(( (20 * CAPACITY + 50) / 100 ))
(( FILL_WIDTH < 2 )) && FILL_WIDTH=2
(( FILL_WIDTH > 18 )) && FILL_WIDTH=20

# Plugged in: a bolt takes the place of the tip. Low and not plugged in: red (same limit as "critical" in config.jsonc)
if [[ "$STATUS" == "Charging" || "$STATUS" == "Full" || "$STATUS" == "Not charging" ]]; then
    END="<path d=\"M22.2 5 L16.6 13.8 H20.2 L19.4 21 L25.4 11.8 H21.6 Z\" fill=\"$FILL\"/>"
    GAP="<path d=\"M22.2 5 L16.6 13.8 H20.2 L19.4 21 L25.4 11.8 H21.6 Z\" stroke=\"#000\" stroke-width=\"3\" stroke-linejoin=\"round\"/>"
else
    [ "$CAPACITY" -le 14 ] && FILL="#d57b76" && OUTLINE="#8a5451"
    END="<path d=\"M23 11 a2 2 0 0 1 0 4 Z\" fill=\"$OUTLINE\"/>"
fi

# Drawn at 26x26, so "size" in config.jsonc must be 26 to stay pixel-aligned
cat <<EOF > /tmp/waybar_battery.svg
<svg xmlns="http://www.w3.org/2000/svg" width="26" height="26" viewBox="0 0 26 26">
  <defs>
    <clipPath id="body"><rect x="1" y="8" width="20" height="10" rx="3"/></clipPath>
    <mask id="gap"><rect width="26" height="26" fill="#fff"/>$GAP</mask>
  </defs>
  <g mask="url(#gap)">
  <rect x="0" y="7" width="22" height="12" rx="4" fill="$TRACK"/>
  <rect x="1" y="8" width="$FILL_WIDTH" height="10" fill="$FILL" clip-path="url(#body)"/>
  <rect x="0.5" y="7.5" width="21" height="11" rx="3.5" fill="none" stroke="$OUTLINE"/>
  </g>
  $END
</svg>
EOF

echo "/tmp/waybar_battery.svg"
