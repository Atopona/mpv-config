-- Original by Scheliux, Dragoner7 which was ported from Ruin0x11
-- Adapted to webp by DonCanjas
-- Modify_: https://github.com/dyphire/mpv-scripts
-- Fixed: lazy directory creation, direct async ffmpeg invocation (no shell injection), UTF-8 paths, temp cleanup

require 'mp.options'
local msg = require 'mp.msg'
local utils = require "mp.utils"

local options = {
    type = "gif",   -- gif or webp
    ffmpeg_path = "ffmpeg",
    dir = "~~desktop/",
    rez = 600,
    fps = 15,
    lossless = 0,
    quality = 90,
    compression_level = 6,
    loop = 0,
}

read_options(options)

local fps = (options.fps ~= nil and options.fps >= 1 and options.fps < 30) and options.fps or 15
local ext = options.type == "webp" and "webp" or "gif"
local text = options.type == "webp" and "webP" or "GIF"

local filters = string.format("fps=%s,scale='trunc(ih*dar/2)*2:trunc(ih/2)*2',setsar=1/1,scale=%s:-1:flags=lanczos", fps, options.rez)
local is_windows = package.config:sub(1, 1) == "\\"
local start_time = -1
local end_time = -1

local function is_protocol(path)
    return type(path) == 'string' and (path:find('^%a[%w.+-]-://') ~= nil or path:find('^%a[%w.+-]-:%?') ~= nil)
end

local function file_exists(name)
    local info = utils.file_info(name)
    return info ~= nil
end

local function ensure_output_directory()
    local output_directory = mp.command_native({ "expand-path", options.dir })
    if output_directory and output_directory ~= "" then
        local meta = utils.file_info(output_directory)
        if not meta or not meta.is_dir then
            local args = is_windows
                and { "cmd", "/c", "mkdir", output_directory }
                or { "mkdir", "-p", output_directory }
            local res = mp.command_native({ name = "subprocess", capture_stdout = true, playback_only = false, args = args })
            if not res or res.status ~= 0 then
                msg.error("Failed to create animated_dir save directory " .. output_directory)
                return nil
            end
        end
    end
    return output_directory
end

local function table_length(t)
    local count = 0
    for _ in pairs(t) do count = count + 1 end
    return count
end

local function esc_for_sub(s)
    s = string.gsub(s, "\\", "/")
    s = string.gsub(s, ":", "\\:")
    s = string.gsub(s, "'", "\\'")
    s = string.gsub(s, "%[", "\\%[")
    s = string.gsub(s, "%]", "\\%]")
    return s
end

local function sanitize_filename(s)
    return (s:gsub('[\\/:*?"<>|%c]', '_'))
end

local function make_animated_internal(burn_subtitles)
    local start_time_l = start_time
    local end_time_l = end_time
    if start_time_l == -1 or end_time_l == -1 or start_time_l >= end_time_l then
        mp.osd_message("Invalid start/end time.")
        return
    end

    local output_directory = ensure_output_directory()
    if not output_directory then return end

    local trim_filters = filters
    local position = start_time_l
    local duration = end_time_l - start_time_l
    local filename = sanitize_filename(mp.get_property("filename/no-ext", "animated"))

    msg.info("Creating " .. text)
    mp.osd_message("Creating " .. text)

    local pathname = mp.get_property("path", "")
    local path = mp.get_property_native("path")
    local temp_video_file = nil
    local cache = mp.get_property_native("cache")
    local cache_state = mp.get_property_native("demuxer-cache-state")
    local cache_ranges = cache_state and cache_state["seekable-ranges"] or {}
    if path and is_protocol(path) or cache == "auto" and #cache_ranges > 0 then
        local pid = mp.get_property_native('pid')
        local temp_path = os.getenv("TEMP") or "/tmp/"
        temp_video_file = utils.join_path(temp_path, "mpv_dump_" .. pid .. ".mkv")
        mp.commandv("dump-cache", start_time_l, end_time_l, temp_video_file)
        position = 0
        filename = sanitize_filename(mp.get_property("media-title", "animated"))
        pathname = temp_video_file
    end

    if burn_subtitles then
        local i = 0
        local tracks_count = mp.get_property_number("track-list/count", 0)
        local subs_array = {}

        while i < tracks_count do
            local t_type = mp.get_property(string.format("track-list/%d/type", i))
            local selected = mp.get_property(string.format("track-list/%d/selected", i))
            local external = mp.get_property(string.format("track-list/%d/external", i))

            if t_type == "sub" then
                local length = table_length(subs_array)
                if selected == "yes" and external == "yes" then
                    msg.info("Error: external subtitles have been selected")
                    mp.osd_message("Error: external subtitles have been selected", 2)
                    if temp_video_file then os.remove(temp_video_file) end
                    return
                else
                    subs_array[length] = selected == "yes"
                end
            end
            i = i + 1
        end

        if table_length(subs_array) > 0 then
            local correct_track = 0
            for index, is_selected in pairs(subs_array) do
                if is_selected then
                    correct_track = index
                end
            end
            trim_filters = trim_filters .. string.format(",subtitles='%s':si=%s", esc_for_sub(pathname), correct_track)
        end
    end

    local file_path = utils.join_path(output_directory, filename)
    local animated_name = nil
    for i = 0, 999 do
        local fn = string.format('%s_%03d.%s', file_path, i, ext)
        if not file_exists(fn) then
            animated_name = fn
            break
        end
    end
    if not animated_name then
        mp.osd_message('No available filenames!')
        if temp_video_file then os.remove(temp_video_file) end
        return
    end

    local args = {
        options.ffmpeg_path, "-y", "-hide_banner", "-loglevel", "error",
        "-ss", tostring(position),
    }
    if burn_subtitles then
        args[#args + 1] = "-copyts"
    end
    args[#args + 1] = "-t"
    args[#args + 1] = tostring(duration)
    args[#args + 1] = "-i"
    args[#args + 1] = pathname
    args[#args + 1] = "-lavfi"
    if options.type == "webp" then
        args[#args + 1] = trim_filters
        args[#args + 1] = "-lossless"
        args[#args + 1] = tostring(options.lossless)
        args[#args + 1] = "-q:v"
        args[#args + 1] = tostring(options.quality)
        args[#args + 1] = "-compression_level"
        args[#args + 1] = tostring(options.compression_level)
    else
        args[#args + 1] = trim_filters .. ",split[s0][s1];[s0]palettegen[p];[s1][p]paletteuse"
    end
    args[#args + 1] = "-loop"
    args[#args + 1] = tostring(options.loop)
    args[#args + 1] = animated_name

    local screenx, screeny = mp.get_osd_size()
    mp.set_osd_ass(screenx, screeny, "{\\an9}● ")

    mp.command_native_async({
        name = "subprocess",
        capture_stdout = true,
        capture_stderr = true,
        playback_only = false,
        args = args
    }, function(success, res)
        mp.set_osd_ass(screenx, screeny, "")
        if temp_video_file then os.remove(temp_video_file) end
        if not success or not res or res.status ~= 0 then
            if res and res.stderr and res.stderr ~= "" then
                msg.error("ffmpeg stderr: " .. res.stderr)
            end
            msg.info("Failed to create " .. animated_name)
            mp.osd_message("Error creating " .. text .. ", check console for more info.")
            return
        end
        msg.info(animated_name .. " created.")
        mp.osd_message(text .. " created.")
    end)
end

local function make_animated_with_subtitles()
    make_animated_internal(true)
end

local function make_animated()
    make_animated_internal(false)
end

local function set_animated_start()
    start_time = mp.get_property_number("time-pos", -1)
    mp.osd_message(text .. " Start: " .. start_time)
end

local function set_animated_end()
    end_time = mp.get_property_number("time-pos", -1)
    mp.osd_message(text .. " End: " .. end_time)
end

mp.add_key_binding("w", "set_animated_start", set_animated_start)
mp.add_key_binding("W", "set_animated_end", set_animated_end)
mp.add_key_binding("Ctrl+w", "make_animated", make_animated)
mp.add_key_binding("Ctrl+W", "make_animated_with_subtitles", make_animated_with_subtitles)
