--[[

    https://github.com/stax76/mpv-scripts

    This script instantly deletes the file that is currently playing
    via keyboard shortcut, the file is moved to the recycle bin and
    removed from the playlist.

    On Linux the app trash-cli must be installed first.
    On Ubuntu: sudo apt install trash-cli

    Usage:
    Add bindings to input.conf:

    # delete directly
    KP0 script-message-to delete_current_file delete-file

    # delete with confirmation
    KP0 script-message-to delete_current_file delete-file KP1 "Press 1 to delete file"

]]--

local utils = require("mp.utils")

local key_bindings = {}
local confirm_key = nil
local file_to_delete = ""
local cleanup_timer = nil

local function file_exists(name)
    if not name or name == "" then
        return false
    end
    local info = utils.file_info(name)
    return info ~= nil and info.is_file == true
end

local function is_protocol(path)
    return type(path) == "string" and (path:match("^%a[%a%d_-]+://") ~= nil)
end

local function delete_file(path)
    local is_windows = package.config:sub(1, 1) == "\\"

    if is_protocol(path) or not file_exists(path) then
        return
    end

    if is_windows then
        local ps_code = [[
            Add-Type -AssemblyName Microsoft.VisualBasic
            [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile('__path__', 'OnlyErrorDialogs', 'SendToRecycleBin')
        ]]

        local escaped_path = string.gsub(path, "'", "''")
        escaped_path = string.gsub(escaped_path, "’", "’’")
        escaped_path = string.gsub(escaped_path, "%%", "%%%%")
        ps_code = string.gsub(ps_code, "__path__", escaped_path)

        mp.command_native_async({
            name = "subprocess",
            playback_only = false,
            detach = true,
            args = { "powershell", "-NoProfile", "-Command", ps_code },
        }, function() end)
    else
        mp.command_native_async({
            name = "subprocess",
            playback_only = false,
            args = { "trash", path },
        }, function() end)
    end
end

local function remove_current_file()
    local count = mp.get_property_number("playlist-count", 0)
    local pos = mp.get_property_number("playlist-pos", -1)
    if pos < 0 then return end

    if count <= 1 then
        mp.commandv("stop")
        mp.commandv("playlist-remove", pos)
        return
    end

    local new_pos = (pos == count - 1) and (pos - 1) or (pos + 1)
    mp.set_property_number("playlist-pos", new_pos)
    mp.commandv("playlist-remove", pos)
end

local function remove_bindings()
    if #key_bindings == 0 then
        return
    end

    for _, name in ipairs(key_bindings) do
        mp.remove_key_binding(name)
    end

    key_bindings = {}
end

local function cleanup()
    if cleanup_timer then
        cleanup_timer:kill()
        cleanup_timer = nil
    end
    remove_bindings()
    file_to_delete = ""
    mp.commandv("show-text", "")
end

local function schedule_delete(target_path)
    -- Release file handle from mpv before moving to recycle bin on Windows
    remove_current_file()
    mp.add_timeout(0.3, function()
        delete_file(target_path)
    end)
end

local function handle_confirm_key()
    local path = mp.get_property("path")
    local target = file_to_delete

    if target ~= "" and target == path then
        cleanup()
        schedule_delete(target)
    end
end

local function add_bindings()
    if #key_bindings > 0 then
        return
    end

    local script_name = mp.get_script_name()
    local name = script_name .. "_key_1"
    key_bindings[#key_bindings + 1] = name
    mp.add_forced_key_binding(confirm_key, name, handle_confirm_key)
end

local function client_message(event)
    local path = mp.get_property("path")
    if not path or is_protocol(path) then return end

    if event.args[1] == "delete-file" and #event.args == 1 then
        schedule_delete(path)
    elseif event.args[1] == "delete-file" and #event.args == 3 and #key_bindings == 0 then
        confirm_key = event.args[2]
        if cleanup_timer then cleanup_timer:kill() end
        cleanup_timer = mp.add_timeout(10, cleanup)
        add_bindings()
        file_to_delete = path
        mp.commandv("show-text", event.args[3], "10000")
    end
end

mp.register_event("client-message", client_message)
