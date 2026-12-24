#!/bin/bash
gamescope -w 1920 -h 1080 -- firefox -P isolated_profile --no-remote

# Lighter alternative: If you want to spoof both tab switches and window switches without running a nested compositor, a Firefox add-on like Always active Window (Always Visible) or Focus & Visibility Guard intercepts document.visibilityState and blur events directly in the browser.
