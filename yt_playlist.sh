#!/bin/bash

# Function to convert total seconds into a human-readable HH:MM:SS format
convert_seconds() {
    local T=$1
    local H=$((T/3600))
    local M=$(( (T%3600)/60 ))
    local S=$((T%60))
    printf "%02d:%02d:%02d" "$H" "$M" "$S"
}

# Function to get and validate user input
get_input() {
    # 1. Get Channel Name
    read -p "Enter the YouTube Channel Name (@channel): " channel_name
    if [[ -z "$channel_name" ]]; then
        echo "Error: Channel name cannot be empty."
        exit 1
    fi

    # 2. Get Keywords for Fuzzy Search
    # Note: Leaving this blank will search for all playlists
    read -p "Enter specific keywords (e.g., Class 11, Class 12). Leave blank to show all: " keywords_input
    
    # Store comma-separated queries in a list
    IFS=',' read -ra search_queries <<< "$keywords_input"
    
    # 3. Get User's choice on Duration Calculation
    read -p "Display Playlist Duration (note - it may consume time) = Y/N: " duration_choice
    duration_choice=$(echo "$duration_choice" | tr '[:upper:]' '[:lower:]')
    if [[ "$duration_choice" != "y" ]] && [[ "$duration_choice" != "n" ]]; then
        echo "Invalid choice. Defaulting to 'N'."
        duration_choice="n"
    fi
}

# Main function to fetch, filter, and display playlists
main() {
    get_input

    echo ""
    echo "Fetching playlists for channel: $channel_name..."
    echo "This may take a moment..."

    # Get a list of all playlist titles and URLs for the channel
    playlist_data=$(yt-dlp --flat-playlist --print "%(title)s;%(url)s" "https://www.youtube.com/$channel_name/playlists")

    if [[ -z "$playlist_data" ]]; then
        echo "No playlists found or channel does not exist."
        exit 0
    fi

    echo ""
    echo "--- Found Playlists ---"
    
    local counter=1
    local playlist_found=false

    IFS=$'\n'
    for line in $playlist_data; do
        local playlist_title=$(echo "$line" | cut -d';' -f1)
        local playlist_url=$(echo "$line" | cut -d';' -f2)
        local lower_playlist_title=$(echo "$playlist_title" | tr '[:upper:]' '[:lower:]')

        # Fuzzy search logic: check if the playlist matches ANY of the queries
        local match=false
        if [[ ${#search_queries[@]} -eq 0 ]]; then
            # No keywords provided, so every playlist is a match
            match=true
        else
            # Iterate through each comma-separated search query
            for query in "${search_queries[@]}"; do
                # Split the query into individual words after converting to lowercase
                IFS=' ' read -ra keywords_in_query <<< "$(echo "$query" | tr '[:upper:]' '[:lower:]')"
                
                # Check if ALL words in the query are present in the title
                local all_words_match=true
                for keyword in "${keywords_in_query[@]}"; do
                    # Use pattern matching to check for the substring
                    if [[ "$lower_playlist_title" != *"$keyword"* ]]; then
                        all_words_match=false
                        break
                    fi
                done
                
                if [[ "$all_words_match" == "true" ]]; then
                    match=true
                    break # Found a match, no need to check other queries
                fi
            done
        fi
        
        # Skip the playlist if it did not match any query
        if [[ "$match" == "false" ]]; then
            continue
        fi

        # Get video count and remove extra spaces using xargs
        local video_count=$(yt-dlp --flat-playlist --print "%(url)s" "$playlist_url" | wc -l | xargs)

        # Handle playlist duration calculation
        local duration_text=""
        if [[ "$duration_choice" == "y" ]]; then
            local total_seconds=$(yt-dlp --flat-playlist --print "%(duration)s" "$playlist_url" | awk '{s+=$1} END {print s}')
            duration_text=" | Duration: $(convert_seconds $total_seconds)"
        fi

        # Display the result in a compact format
        printf "%d. Playlist: %s | Videos: %s%s\n" "$counter" "$playlist_title" "$video_count" "$duration_text"
        
        ((counter++))
        playlist_found=true
    done

    if [[ "$playlist_found" == "false" ]]; then
        echo "No playlists matched the specified keywords."
    fi
}

# Run the main function
main