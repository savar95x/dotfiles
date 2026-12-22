#!/bin/sh
mpc status '%currenttime% %totaltime% %percenttime%' | tr -d '%' | {
	read -r now total pct
	printf '{"now":"%s","total":"%s","pct":%s}\n' "${now:-0:00}" "${total:-0:00}" "${pct:-0}"
}
