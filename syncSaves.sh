#!/bin/bash

# Init Variables
SAVE_DIR="."
PPSSPP_CMD="flatpak run org.ppsspp.PPSSPP"

IGNORE=0
VERBOSE=0

# Function for displaying help information
usage() {

    # $0 is the script name
	echo "Usage: $0 [OPTIONS]"
	echo "Simple script for syncing PPSSPP saves using github."
	echo "Mainly for usage with the SteamDeck"
	echo "Options:"
	echo "	-s, --save-path		Path to SAVEDATA folder relative to script location. [Required, default: .]"
	echo "	-c, --command		Command to launch PPSSPP. Example: $PPSSPP_CMD [Required, overwitten by -i, default: $PPSSPP_CMD]"
	echo "	-i,	--ignore-launch	Ignore ppsspp launch command"
	echo "	-v,	--verbose		Enable verbose mode"
	echo "	-h,	--help			Show help message"
	exit 1
}

PARSED_ARGS=$(getopt --options s:c:ivh --longoptions save-path:,command:,ignore-launch,verbose,help --name "$0" -- "$@")
# s value c value i v h ?
if [ $? -ne 0 ]; then # check last given exit status, 0 means everything works, other ones... not so much 
	echo "Usage: $0 [OPTIONS]"
	echo "Use -h or --help for more help"
    exit 1
fi

# Evaluate and set flags
eval set -- "$PARSED_ARGS" 
# $1 here is the flag, so we're checking if the current flag is in the case block
# $2 is the value 
while true; do
	case "$1" in
		-s|--save-path) 	SAVE_DIR="$2"; shift 2 ;; 	# Capture SAVE_DIR
		-c|--command) 		PPSSPP_CMD="$2"; shift 2 ;;	# Capture PPSSPP launch command
		-i|--ignore-launch)	IGNORE=1; shift ;;			# Set IGNORE flag
		-v|--verbose)		VERBOSE=1; shift ;;			# Set VERBOSE flag
		-h|--help) usage ;;								# Show help
		--) shift; break ;;								# End of Flags from getopt. Rest are positional args
		*) echo "[ERROR] Unexpected flag $1" >&2; usage ;; # Send to stderr
	esac
done
# shift changes what arg is parsed from the flag array

# Enter save directory, or quit the program if cd fails
cd "$SAVE_DIR" || exit 1

echo "[INFO] Starting save pull"

# Attempt to fetch changes
if ! git fetch
then
    echo "[ERROR] Fetch failed" >&2
    exit 1
fi

# Attempt to pull
if ! git pull
then
    echo "[ERROR] Pull failed" >&2
    exit 1
fi

if [ $IGNORE -eq 0 ]
then
	# Launch PPSSPP in the background
	if [ $VERBOSE -eq 1 ]
   	then
		echo "[VERBOSE] Launching PPSSPP..."
	fi

	# verbose lookup if command exists.
	if ! command -v $PPSSPP_CMD >/dev/null 2>&1
		then
   		echo "[ERROR] PPSSPP command $PPSSPP_CMD not found!" >&2
    	exit 1
	fi

	eval "$PPSSPP_CMD" & #evaluate string as a command and not string

	# Get PPSSPP PID with $! - the process ID of the last background command. 
	PPSSPP_PID=$!

	# Wait for PPSSPP to appear
	if [ $VERBOSE -eq 1 ]
   	then
		echo "[VERBOSE] Waiting for PPSSPP to start..."
	fi
		
	until pgrep -f PPSSPP > /dev/null
	do
	    sleep 1
	done

	# wait until PPSSPP exits
	if [ $VERBOSE -eq 1 ] 
	then
		echo "[VERBOSE] PPSSPP running"
	fi	
	wait $PPSSPP_PID
fi

(
if [ $IGNORE -eq 0 ] && [ $VERBOSE -eq 1 ]
then
	echo "[VERBOSE] PPSSPP closed. Syncing saves..."
fi

if git diff
then
    git add -u
    git commit -m "PPSSPP session $(date '+%Y-%m-%d %H:%M:%S')"
    git push
    echo "[INFO] Sync complete"
else
    echo "[INFO] No changes"
fi
exit 0
) & # Open as a sub process for SteamDeck purposes
disown # Dettach sub process from parent
exit 0
