## Function to clone a github repo to ~/Downloads/temp and cd into it after cloning
##[Klone] 
function klone --description "Safely clone and store your specimen"
##==[Get the orginal directory and cd home to prevent errors]
    set -l orig_dir (pwd)
	cd
##==[Parse arguments and verify repo/branch exists on remote]
    set -l args
    set -l val_branch "default"
    set -l skip_next 0

    for arg in $argv
        if test $skip_next -eq 1
            set val_branch "$arg"
            set skip_next 0
            continue
        end

        switch $arg
            case -b --branch
                set skip_next 1
            case '-b=*' '--branch=*'
                set val_branch (string replace -r '^(-b|--branch)=' '' -- "$arg")
            case '-*'
                # Ignore other flags
            case '*'
                set -a args $arg
        end
    end

    set -l repo_valid 1
    if test (count $args) -ge 1 -a $skip_next -eq 0
        if test "$val_branch" != "default"
            env GIT_TERMINAL_PROMPT=0 git ls-remote --exit-code "$args[1]" "$val_branch" >/dev/null 2>&1
            set repo_valid $status
        else
            env GIT_TERMINAL_PROMPT=0 git ls-remote --exit-code "$args[1]" >/dev/null 2>&1
            set repo_valid $status
        end
    end

    if test $repo_valid -ne 0
        set_color 8754ab
        cat ~/.config/fish/ascii/realeye.txt  
        printf "┌───────────────────────────┐\n"
        printf "│ [Error]:                  │\n"
        printf "│ No Specimen found...      │\n"
        printf "│ Origin not recognized...  │\n"
        printf "└───────────────────────────┘\n"
        set_color normal
        return 1
    end

##===[Go back to Original directory, Create Temp folder and cd into it]
    cd $orig_dir
    set_color c97c44
    echo
    printf "┌────────────────────┐\n"
    printf "│ Moving cryopods... │\n"
    printf "└────────────────────┘\n"
	set_color de733e
    printf "┌───────────────────────┐\n"
    printf "│ Preparing for kloning │\n"
    printf "└───────────────────────┘\n"
	set_color FF504F
        
    cat ~/.config/fish/ascii/cryopod.txt
    mkdir -p ~/Downloads/temp
    and cd ~/Downloads/temp
    or return 1

##======[Variables]
##==========[Colors]
            set -l foreground   "FF504F"
            set -l specimen  "de733e"
            set -l owner_col "d47841" 
            set -l origin    "c97c44"
            set -l branch_col "c9883b"
            set -l rstatus    "c99438"
    
##==========[Icons]
            set -l icon_repo ""
            set -l icon_owner "" 
            set -l icon_link ""
            set -l icon_branch ""  
            set -l icon_stat ""

##==========[Box Values]
            set -l val_repo "NULL"
            set -l val_owner "NULL" 
            set -l val_url "NULL"
            set -l val_stat "Failed"
            set -l clone_ok 1


##==[Git clone]
	set -l status_file "/tmp/klone_status.$fish_pid"
    rm -f "$status_file"
    fish -c 'git clone --quiet $argv[2..-1] 2>/dev/null; echo $status > $argv[1]' -- "$status_file" $argv &
    set -l clone_pid $last_pid

##==[Progress Bar]==##
    set -l bars "▰▱▱▱▱▱▱▱▱▱" "▰▰▱▱▱▱▱▱▱▱" "▰▰▰▱▱▱▱▱▱▱" "▰▰▰▰▱▱▱▱▱▱" "▰▰▰▰▰▱▱▱▱▱" \
                "▱▰▰▰▰▰▱▱▱▱" "▱▱▰▰▰▰▰▱▱▱" "▱▱▱▰▰▰▰▰▱▱" "▱▱▱▱▰▰▰▰▰▱" "▱▱▱▱▱▰▰▰▰▰" \
                "▱▱▱▱▱▱▰▰▰▰" "▱▱▱▱▱▱▱▰▰▰" "▱▱▱▱▱▱▱▱▰▰" "▱▱▱▱▱▱▱▱▱▰"
    set -l idx 1
    set -l num_bars (count $bars)

##==[Hide the cursor and draw the progress box]
	tput civis
	printf '┌───────────────────────┐\n'
	printf '│ %-21s │\n' 'Acquiring specimen...'
	printf '│ %s │\n' "$big_bar"
	printf '└───────────────────────┘\n'

##==[Move up to the progress row]
tput cuu 2

##==[Progress Animation Loop]
	while kill -0 $clone_pid 2>/dev/null
    	set -l big_bar (string replace -a '▰' '▰▰' -- $bars[$idx])
    	set big_bar (string replace -a '▱' '▱▱' -- $big_bar)

##======[1 leading space + 20 bar cells + 12 trailing spaces]
		printf '\r│ %s  │' "$big_bar"
    	set idx (math "$idx % $num_bars + 1")
    	sleep 0.1
	end
    wait $clone_pid 2>/dev/null

##==[Move to the top border, then clear the box and everything below it]
	tput cuu 2
	printf '\r\033[J'

#==[Retrieve the saved exit status of the background git clone process]
    set -l git_exit 1
    if test -f "$status_file"
        set git_exit (string trim (cat "$status_file"))
        rm -f "$status_file"
    end

##==[Git Exit]
    if test "$git_exit" -eq 0
        set clone_ok 0

##==[Capture the URL ($args[1]) and target folder name]
        set -l repo_url $args[1]
        set -l repo_dir ""
        if test (count $args) -ge 2
            set repo_dir $args[2]
        else if test (count $args) -eq 1
            set repo_dir (string replace -r '\.git$' '' (basename $args[1]))
        end

        if test -n "$repo_dir" -a -d "$repo_dir"
            set val_repo "$repo_dir"
            set val_url "$repo_url"
            set val_stat "Success"

##==========[Extract owner name]
			set -l clean_url (string replace -r '/+$' '' -- "$repo_url")
        	set -l owner_match (string match -r '[:/]([^/:]+)/[^/]+$' -- "$clean_url")
        	if test (count $owner_match) -ge 2
            	set val_owner "$owner_match[2]"
        	end

##==========[Read the actual checked-out branch name from the cloned repo]
            set -l detected_branch (git -C "$repo_dir" branch --show-current 2>/dev/null)
            if test -n "$detected_branch"
                set val_branch "$detected_branch"
            end
        end
    end

##==[Klone Report box]
##====[Plain text lines to measure exact length]
        set -l line1 "$icon_repo Specimen: $val_repo"
        set -l line2 "$icon_owner Owner:    $val_owner"
        set -l line3 "$icon_link Origin:   $val_url"
        set -l line4 "$icon_branch Branch:   $val_branch"
        set -l line5 "$icon_stat Status:   $val_stat"

##====[Find the longest line to set dynamic box width]
        set -l len1 (string length -- "$line1")
        set -l len2 (string length -- "$line2")
        set -l len3 (string length -- "$line3")
        set -l len4 (string length -- "$line4")
        set -l len5 (string length -- "$line5")

        set -l max_len $len1
        for l in $len2 $len3 $len4 $len5
            if test $l -gt $max_len
                set max_len $l
            end
        end

##==[Calculate padding for right-side alignment]
    set -l pad1 (string repeat -n (math "$max_len - $len1") " ")
    set -l pad2 (string repeat -n (math "$max_len - $len2") " ")
    set -l pad3 (string repeat -n (math "$max_len - $len3") " ")
    set -l pad4 (string repeat -n (math "$max_len - $len4") " ")
    set -l pad5 (string repeat -n (math "$max_len - $len5") " ")
    set -l border (string repeat -n (math "$max_len + 2") "─")

##==[Check if NULL]
    if test "$val_repo" != "NULL"
        cat ~/.config/fish/ascii/face.txt
		set -l message "Specimen ["(set_color --bold $specimen)"$val_repo"(set_color $foreground)"] cloned successfully..."
		set -l width (math (string length --visible -- "$message") + 2)
		set -l tborder (string repeat --count $width -N '─')
		printf '┌%s┐\n' $tborder
		printf '│ %s │\n' "$message"
		printf '└%s┘\n' $tborder
    else
        set foreground "503c61"
        set specimen  "8754ab"
        set owner_col "7c4f9d"
        set origin    "724a8f"
        set branch_col    "624478"
        set rstatus    "624478"
        set_color 8754ab
        cat ~/.config/fish/ascii/realeye.txt
    	printf "┌────────────────────────────────┐\n"
    	printf "│ [Warning]:                     │\n"
    	printf "│ Cryopod Malfunction...         │\n"
	   	printf "│ Specimen aquisition failed...  │\n"
 	  	printf "└────────────────────────────────┘\n"
    end

##==[Print report box]
    set_color $foreground
    printf "╭%s╮\n" "$border"
    printf "│ %s%s Specimen: %s%s%s%s │\n" (set_color --bold $specimen) "$icon_repo" (set_color --bold $foreground) "$val_repo" "$pad1" (set_color $foreground)
    printf "│ %s%s Type:     %s%s%s%s │\n" (set_color --bold $branch_col) "$icon_branch" (set_color $foreground) "$val_branch" "$pad4" (set_color $foreground)
    printf "│ %s%s Creator:  %s%s%s%s │\n" (set_color --bold $owner_col) "$icon_owner" (set_color $foreground) "$val_owner" "$pad2" (set_color $foreground)
    printf "│ %s%s Origin:   %s%s%s%s │\n" (set_color --bold $origin) "$icon_link" (set_color $foreground) "$val_url" "$pad3" (set_color $foreground)
    printf "│ %s%s Status:   %s%s%s%s │\n" (set_color --bold $rstatus) "$icon_stat" (set_color $foreground) "$val_stat" "$pad5" (set_color $foreground)
    printf "╰%s╯\n" "$border"
    set_color $foreground

##==[Confirmation Prompt]==##

        if test "$clone_ok" -eq 0 -a "$val_repo" != "NULL"
            set -l prompt_msg "Enter [$val_repo] cryopod?"
            set -l prompt_width (math (string length -- "$prompt_msg") + 2)
            set -l prompt_border (string repeat -n $prompt_width "─")

##==========[Draw the confirmation boxes]
            set_color $foreground
            echo "╭$prompt_border╮ ╭───╮"
            printf "│ %s%s%s │ │   │\n" (set_color $specimen) "$prompt_msg" (set_color $foreground)
            echo "╰$prompt_border╯ ╰───╯"
            printf "┌─────────────────────┐ ┌────────────────┐\n"
            printf "│ [Enter]: Konfirm... │ │ [Q]: Kancel... │\n"
            printf "└─────────────────────┘ └────────────────┘\n"
            set_color normal

##==========[Park cursor in the small box]
            tput cuu 5
            tput cuf (math $prompt_width + 5)
            tput sc
            tput civis

##==========[Read single keypress safely without breaking terminal formatting]
            while true
                read -n 1 -s -P "" char
                tput rc
                # Check for Enter (empty string when Enter is pressed in Fish read)
                if test -z "$char" -o "$char" = \r -o "$char" = \n
                    printf "%s✔%s │\n" (set_color $specimen) (set_color normal)
                    set_color $foreground
                    printf "╰%s╯ ╰───╯\n" "$prompt_border"
                    printf "┌─────────────────────┐ ┌────────────────┐\n"
                    printf "│ [Enter]: Konfirm... │ │ [Q]: Kancel... │\n"
                    printf "└─────────────────────┘ └────────────────┘\n"
                    set_color normal
                    cd "$val_repo"
                    break
                # Check for q or Q
                else if string match -qi "q" "$char"
                    printf "%s🗙%s │\n" (set_color $specimen) (set_color normal)
                    set_color $foreground
                    printf "╰%s╯ ╰───╯\n" "$prompt_border"
                    printf "┌─────────────────────┐ ┌────────────────┐\n"
                    printf "│ [Enter]: Konfirm... │ │ [Q]: Kancel... │\n"
                    printf "└─────────────────────┘ └────────────────┘\n"
                    set_color normal
                    cd "$orig_dir"
                    break
                end
            end
        else
                    cd "$orig_dir"
        end
    tput cnorm
	return $clone_ok
end
