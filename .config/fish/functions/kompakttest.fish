function kompakt
##==[Enable targeting other directories]
    set -l target_dir (realpath -- (test -n "$argv[1]"; and echo "$argv[1]"; or echo "."))

##==[Check targeted directory]
    if not test -d "$target_dir"
        echo ""
        cat ~/.config/fish/ascii/failed-kompakt-nodir.txt
##======[Set box size for URL does not exist]        
	set -l message "$argv[1] does not exist in this reality..."
	set -l width (math (string length --visible -- "$message") + 2)
	set -l border (string repeat --count $width -N '─')

	printf '┌%s┐\n' $border
	printf '│ %s │\n' "$message"
	printf '└%s┘\n' $border
##======[Set box size for URL does not exist] [End]
        echo ""
        return 1
    end

##==[Confirmation Prompt]
    echo
    cat ~/.config/fish/ascii/cardboard.txt
    
##======[Set box size for Target]
	set -l message "[Target]: [$target_dir?]"
	set -l width (math (string length --visible -- "$message") + 2)
	set -l tborder (string repeat --count $width -N '─')
	printf '┌%s┐\n' $tborder
	printf '│ %s │\n' "$message"
	printf '└%s┘\n' $tborder
    
##==[Set boxes for confirmation]
    printf "┌─────────────────────┐ ┌─────────────────────┐ \n"
    printf "│ [Enter]: Konfirm... │ │ [CTRL+C]: Kancel... │ \n"
    printf "└─────────────────────┘ └─────────────────────┘ \n"

    while true
        read --local --nchars 1 --silent --prompt-str="" key
        set -l read_status $status

        if test $read_status -ne 0
            cat ~/.config/fish/ascii/failed-kompakt-cancel.txt
            echo ""
            return 0
        end
        
        if test -z "$key"
            break
        end
    end        
##==[Count Progressbar]
    printf "\n\n\n\033[3A\033[s"
    set -l all_items "$target_dir"/*
    set -l total (count $all_items)
    set -l processed 0
    
##==[Define target folders and empty lists]
    set -l folders Images Videos Audio Folder Zip Docs Code Executables Fonts temp 
    set -l moved_Images
    set -l moved_Videos
    set -l moved_Audio
    set -l moved_Folder
    set -l moved_Zip
    set -l moved_Docs
    set -l moved_Code
    set -l moved_Executables
    set -l moved_Fonts

##==[Check the Items being moved]
    for item in "$target_dir"/*
    
##=====[Progress Bar]
        set processed (math $processed + 1)

        if test $total -gt 0
            set -l width 38
            set -l filled (math "round($processed * $width / $total)")

            # Left cap
            set -l left_cap \uee00
            if test $filled -ge 1
                set left_cap \uee03
            end

            # Right cap
            set -l right_cap \uee02
            if test $filled -ge $width
                set right_cap \uee05
            end

            # Middle segments
            set -l mid_total (math "$width - 2")
            set -l mid_filled (math "max(0, min($mid_total, $filled - 1))")
            set -l mid_empty (math "$mid_total - $mid_filled")

            set -l bar (string join -- "" \
                $left_cap \
                (string repeat -n $mid_filled \uee04) \
                (string repeat -n $mid_empty \uee01) \
                $right_cap)

            set -l bottom_row (tput lines)

            # Save cursor -> jump to bottom row -> clear line -> print bar -> restore cursor
            printf "\033[s\033[%d;1H\033[2K%s\033[u" $bottom_row "$bar"
        end

##======[Skip if the directory is empty]
        test -e "$item"; or continue

        set -l name (path basename -- "$item")

##======[Skip target folders]
        if contains -- "$name" $folders
            continue
        end

##======[Check if item is an existing directory]
        if test -d "$item"
            mkdir -p "$target_dir/Folder"
            mv -- "$item" "$target_dir/Folder/"
            set -a moved_Folder "$name"
            continue
        end

##======[Extract the file extension, convert to lowercase and move to respective directory]
        set -l ext (path extension -- "$item" | string lower)

        switch $ext
            case .png .jpg .jpeg .webp .gif .svg .heic .heif .avif .bmp .tiff .tif .ico .raw .cr2 .nef .arw .psd
                mkdir -p "$target_dir/Images"
                mv -- "$item" "$target_dir/Images/"
                set -a moved_Images "$name"
            case .mp4 .mov .webm .mkv .ts .m2ts .avi .flv .3gp
                mkdir -p "$target_dir/Videos"
                mv -- "$item" "$target_dir/Videos/"
                set -a moved_Videos "$name"
            case .mp3 .wav .aac .m4a .ogg .oga .opus .flac .aiff .aif .alac .wma .mid .midi .amr
                mkdir -p "$target_dir/Audio"
                mv -- "$item" "$target_dir/Audio/"
                set -a moved_Audio "$name"
            case .zip .rar .7z .tar.gz .tgz .tar.xz .txz .tar.vz2 .tbz2 .tar.zst .tzst .iso .dmg .cab
                mkdir -p "$target_dir/Zip"
                mv -- "$item" "$target_dir/Zip/"
                set -a moved_Zip "$name"
            case .pdf .doc .docx .rtf .odt .xls .xlsx .ppt .pptx .xml
                mkdir -p "$target_dir/Docs"
                mv -- "$item" "$target_dir/Docs/"
                set -a moved_Docs "$name"
            case .c .h .cpp .hpp .cc .py .pyw .js .mjs .cjs .ts .tsx .jsx .java .kt .kts .cs .go .rs .rb .php .swift .scala .sc .lua .pl .pm .sh .bash .zsh .ps1 .bat .cmd .html .htm .css .scss .sql .json .jsonc .yaml .yml .toml .ini .xml .md .txt .Makefile .fish 
                mkdir -p "$target_dir/Code"
                mv -- "$item" "$target_dir/Code/"
                set -a moved_Code "$name"
            case .exe .sh .bat .cmd .com .ps1 .app .bin .run .jar .csh .ksh .command .scr .apk .ipa .appimage .out .elf .x86 .x86_64 .ahk .vbs .wsf .hta .msi
                mkdir -p "$target_dir/Executables"
                mv -- "$item" "$target_dir/Executables/"
                set -a moved_Executables "$name"
            case .otf .ttf .woff .woff2 .eot .svg .pfb .pfm .sfd .bdf .pcf .fon .fnt .dfont 
                mkdir -p "$target_dir/Fonts"
                mv -- "$item" "$target_dir/Fonts/"
                set -a moved_Fonts "$name"
	end
    end
    
     ##==[Clear working progress bar before report output]
    if test $total -gt 0
        printf "\033[u\033[2K\033[1B\033[2K\033[1B\033[2K\033[u"
    end

##==[Print report box of each folder]
    set -l any_moved 0
    for folder in $folders
        set -l var_name "moved_$folder"
        set -l items $$var_name

#=======[Check if any item was moved to a specific folder]
        if test (count $items) -gt 0
	
##======[Set box for Kompakted] [end]	
            set any_moved 1
            set -l title "[$folder]"
            set -l max_len (string length -- "$title")

##==========[Find the longest filename to size the box]
            for f in $items
                set -l f_len (math (string length -- "$f") + 2)
                if test $f_len -gt $max_len
                    set max_len $f_len
                end
            end

##==========[Calculate top border padding around the folder title]
            set -l title_len (string length -- "$title")
            set -l right_dashes (math "$max_len - $title_len + 1")

##==========[Print top border with title]
            printf "┌─%s%s┐\n" "$title" (string repeat -n $right_dashes "─")

##==========[Print each moved file inside the box]
            for f in $items
                set -l pad (math "$max_len - "(string length -- "$f"))
                printf "│ %s%s │\n" "$f" (string repeat -n $pad " ")
            end

##==========[Print bottom border]
            printf "└%s┘\n\n" (string repeat -n (math "$max_len + 2") "─")
        end
    end

##==[Check if any items were moved]
    if test $any_moved -eq 0
        cat ~/.config/fish/ascii/failed-kompakt-noitem.txt
    printf "┌─────────────────────────────┐\n"
    printf "│  No valid items to kompakt  │\n"
    printf "└─────────────────────────────┘\n"
        
    else
##==[Print completion box]
	set -l message "[Kompakted]: [$target_dir]"
	set -l width (math (string length --visible -- "$message") + 2)
	set -l kborder (string repeat --count $width -N '─')
	printf '┌%s┐\n' $kborder
	printf '│ %s │\n' "$message"
	printf '└%s┘\n' $kborder
    end
end
