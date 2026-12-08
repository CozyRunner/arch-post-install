# Base colors (Dark)
set -g fish_color_normal '#d3dae3'
set -g fish_color_command '#71f79f'
set -g fish_color_keyword '#bb9af7'
set -g fish_color_quote '#fdbc4b'
set -g fish_color_redirection '#7fbfff'
set -g fish_color_end '#8b9199'
set -g fish_color_error '#ff6b6b'
set -g fish_color_param '#d3dae3'
set -g fish_color_comment '#8b9199'
set -g fish_color_cancel '#ff6b6b'
set -g fish_color_valid_path --underline

# UI states & Completion pager
set -g fish_color_match --background='#7fbfff'
set -g fish_color_selection '#1a1c20' --bold --background='#fdbc4b'
set -g fish_color_search_match '#1a1c20' --background='#fdbc4b'
set -g fish_color_history_current --bold
set -g fish_color_operator '#0088a8'
set -g fish_color_escape '#0088a8'
set -g fish_color_autosuggestion '#8b9199'
set -g fish_pager_color_progress '#a9b1d6'
set -g fish_pager_color_prefix '#7aa2f7' --bold
set -g fish_pager_color_completion '#d3dae3'
set -g fish_pager_color_description '#8b9199'
set -g fish_pager_color_selected_background --background='#313244'
set -g fish_pager_color_selected_completion '#e2e8f0' --bold
set -g fish_pager_color_selected_description '#cbd5e1'

# Prompt fallbacks
set -g fish_prompt_color_logo cyan
set -g fish_prompt_color_time purple
set -g fish_prompt_color_user green
set -g fish_prompt_color_cwd normal
set -g fish_prompt_color_git magenta
set -g fish_prompt_color_symbol yellow
