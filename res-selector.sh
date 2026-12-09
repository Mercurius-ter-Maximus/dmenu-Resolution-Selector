#!/usr/bin/env bash

# Exit on command error (-e), unset variable (-u), or pipeline failure (-o pipefail)
set -euo pipefail

# Allows to override the menu provider with another dmenu launcher (defaults to vicinae)
MENU_CMD="${MENU_CMD:-vicinae dmenu}"

# Verify required runtime dependencies exist in PATH
LAUNCHER_BIN="${MENU_CMD%% *}"
for dep in wlr-randr awk "$LAUNCHER_BIN"; do
    if ! command -v "$dep" &>/dev/null; then
        echo "Error Required dependency '$dep' is not installed or not in PATH" >&2
        exit 1
    fi
done

# Storage location for monitor favourite resolution and refresh rates
FAV_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/vicinae-res-selector"
FAV_FILE="${FAV_DIR}/favourites"
mkdir -p "$FAV_DIR"
touch "$FAV_FILE"

# 1. SELECT DISPLAY

# Query connected displays and format them to be more human readable
# Example wlr-randr output: DP-1 "Lenovo Group Limited L32p-30 U511CG5A (DP-1)" -> Lenovo Group Limited L32p-30 - DP-1
MONITOR_LIST=""
# Splitting text based on quotation marks '"' and ensuring it runs in the parent shell
while IFS='"' read -r port full_desc _; do
    # Trimming trailing spaces: "DP-1 " -> "DP-1"
    port="${port// /}"
    # Trimming serial and port off the end: removing " U511CG5A (DP-1)"
    name="${full_desc% * *}"

    MONITOR_LIST+="${name} - ${port}"$'\n'
done < <(wlr-randr | grep -E '^[A-Z]')

# Open Vicinae menu for monitor selection
DISP_SELECTION=$(echo -n "$MONITOR_LIST" | $MENU_CMD -p "Select Display:")

# Check if we want to cancel viewing the list of displays acts as a guard clause
if [ -z "$DISP_SELECTION" ]; then
    echo "No display selected. Exiting"
    exit 0
fi

# Extracting just the port name into CHOSEN_DISP by removing everything up to the -
# Lenovo Group Limited L32p-30 - DP-1 -> DP-1
CHOSEN_DISP="${DISP_SELECTION##*- }"
# Lenovo Group Limited L32p-30 - DP-1 -> Lenovo Group Limited L32p-30
CHOSEN_NAME="${DISP_SELECTION% - *}"


# 2. GATHER MODES AND FAVOURITES

# Extract saved favourites for this specific monitor
MONITOR_FAVS=""
while IFS='|' read -r saved_monitor saved_mode; do
    if [ "$saved_monitor" = "$CHOSEN_NAME" ]; then
        MONITOR_FAVS+="★ ${saved_mode}"$'\n'
    fi
done < "$FAV_FILE"

# Query and deduplicate all valid modes from wlr-randr
ALL_MODES=$(wlr-randr | awk -v target="$CHOSEN_DISP" '
    /^[A-Z]/ { if ($1 == target) found = 1; else found = 0 }
    found && /px/ {
        resolution   = $1
        raw_rate     = $3
        rounded_rate = int(raw_rate + 0.5)
        printf "%s @ %d Hz\n", resolution, rounded_rate
    }
' | awk '!seen[$0]++')

# Filter out modes that are already pinned so no duplicates appear in the list below
REMAINING_MODES=$(printf "%s\n%s" "$MONITOR_FAVS" "$ALL_MODES" | awk '
    NF {
        is_fav = sub(/^★ /, "")
        if (!seen[$0]++ && !is_fav) print $0
    }
')


# 3. BUILD MENU WITH DIVIDERS & PROMPT

DIVIDER="────────────────────────────────────────"
MANAGE_OPTION="⚙ Manage Favourites"

MENU_ITEMS=""

# Layer 1: Pinned favourites (divider only added if favourites exist)
if [ -n "$MONITOR_FAVS" ]; then
    MENU_ITEMS+="${MONITOR_FAVS}"
    MENU_ITEMS+="${DIVIDER}"$'\n'
fi

# Layer 2: Remaining non-favourite modes
if [ -n "$REMAINING_MODES" ]; then
    MENU_ITEMS+="${REMAINING_MODES}"$'\n'
fi

# Layer 3: Bottom divider and management option
MENU_ITEMS+="${DIVIDER}"$'\n'
MENU_ITEMS+="${MANAGE_OPTION}"

MODE_SELECTION=$(echo -n "$MENU_ITEMS" | $MENU_CMD -p "Select Resolution for ${CHOSEN_NAME}:")

if [ -z "$MODE_SELECTION" ]; then
    echo "No selection made. Exiting."
    exit 0
fi

# Guard clause: exit safely if the user pressed Enter on a divider line
if [ "$MODE_SELECTION" = "$DIVIDER" ]; then
    echo "Divider selected. Exiting."
    exit 0
fi


# 4. BRANCH: MANAGE FAVOURITES VS APPLY MODE

# If manage favourites is selected, open toggle sub-menu to pin/unpin modes
if [ "$MODE_SELECTION" = "$MANAGE_OPTION" ]; then
    DONE_OPTION="✔ Done (Return to Menu)"

    while true; do
        # Rebuild the toggle list with the current state of the favourite resolution file
        TOGGLE_LIST="${DONE_OPTION}"$'\n'
        while read -r mode; do
            [ -z "$mode" ] && continue
            if grep -Fxq "${CHOSEN_NAME}|${mode}" "$FAV_FILE"; then
                TOGGLE_LIST+="[★ Pinned]   $mode"$'\n'
            else
                TOGGLE_LIST+="[  Unpinned] $mode"$'\n'
            fi
        done <<< "$ALL_MODES"

        # Prompt vicinae
        TOGGLE_SELECTION=$(echo -n "$TOGGLE_LIST" | $MENU_CMD -p "Toggle Favourite for ${CHOSEN_NAME}:")

        # Exit loop on Esc or when Done is selected
        if [ -z "$TOGGLE_SELECTION" ] || [ "$TOGGLE_SELECTION" = "$DONE_OPTION" ] ; then
            break
        fi

        # Strip bracket prefix to get clean mode
        TARGET_MODE="${TOGGLE_SELECTION#*] }"

        if grep -Fxq "${CHOSEN_NAME}|${TARGET_MODE}" "$FAV_FILE"; then
            TMP_FILE=$(mktemp "{$FAV_DIR}/fav.XXXXXX")
            grep -v -F "${CHOSEN_NAME}|${TARGET_MODE}" "$FAV_FILE" > "$TMP_FILE" || true
            mv "${FAV_FILE}.tmp" "$FAV_FILE"
        else
            echo "${CHOSEN_NAME}|${TARGET_MODE}" >> "$FAV_FILE"
        fi
    done

    # Re-execute the script to immediately show the updated favourites in the main menu
    exec "$0"
fi


# 5. APPLY

CLEAN_MODE="${MODE_SELECTION#★ }"

# Extract resolution and rounded rate
read -r TARGET_RES _ TARGET_RATE _ <<< "$CLEAN_MODE"

# Look up the exact hardware clock float
CHOSEN_MODE=$(wlr-randr | awk -v target="$CHOSEN_DISP" -v res="$TARGET_RES" -v rate="$TARGET_RATE" '
    /^[A-Z]/ { if ($1 == target) found = 1; else found = 0 }
    found && $1 == res && int($3 + 0.5) == rate {
        printf "%s@%sHz\n", $1, $3
        exit
    }
')

wlr-randr --output "$CHOSEN_DISP" --mode "$CHOSEN_MODE"

echo "Successfully applied $CHOSEN_MODE to $CHOSEN_DISP"
