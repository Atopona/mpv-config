-- SOURCE: https://github.com/kelciour/mpv-scripts/blob/master/sub-export.lua
-- Fixed: direct async ffmpeg invocation (no shell quoting/injection), UTF-8 paths, sanitized filenames

local msg = require 'mp.msg'
local utils = require 'mp.utils'
local options = require "mp.options"

---- Script Options ----
local o = {
    ffmpeg_path = "ffmpeg",
    -- eng=English, chs=Chinese
    language = "eng",
}

options.read_options(o)
------------------------

local TEMP_DIR = os.getenv("TEMP") or "/tmp"

local function sanitize_filename(str)
    return (str:gsub('[\\/:*?"<>|%c]', '_'))
end

local function dir_exists(dir)
    if not dir or dir == "" then return false end
    local info = utils.file_info(dir)
    return info ~= nil and info.is_dir == true
end

local function is_protocol(path)
    return type(path) == "string" and (path:find('^%a[%w.+-]-://') ~= nil or path:find('^%a[%w.+-]-:%?') ~= nil)
end

local function export_selected_subtitles()
    local i = 0
    local tracks_count = mp.get_property_number("track-list/count", 0)
    local path = mp.get_property("path")
    if not path then return end

    while i < tracks_count do
        local track_type = mp.get_property(string.format("track-list/%d/type", i))
        local track_index = mp.get_property_number(string.format("track-list/%d/ff-index", i))
        local track_selected = mp.get_property(string.format("track-list/%d/selected", i))
        local track_title = mp.get_property(string.format("track-list/%d/title", i))
        local track_lang = mp.get_property(string.format("track-list/%d/lang", i))
        local track_external = mp.get_property(string.format("track-list/%d/external", i))
        local track_codec = mp.get_property(string.format("track-list/%d/codec", i), "")

        if track_type == "sub" and track_selected == "yes" then
            if track_external == "yes" then
                if o.language == 'chs' then
                    msg.info("错误:已选择外部字幕")
                    mp.osd_message("错误:已选择外部字幕", 2)
                else
                    msg.info("Error: external subtitles have been selected")
                    mp.osd_message("Error: external subtitles have been selected", 2)
                end
                return
            end

            if not track_index then
                msg.error("Failed to determine ff-index for selected subtitle track")
                return
            end

            local dir, filename = utils.split_path(path)
            local fname = sanitize_filename(mp.get_property("filename/no-ext", "subtitle"))
            local index = string.format("0:%d", track_index)
            local video_file = is_protocol(path) and path or utils.join_path(dir, filename)

            local subtitles_ext = ".srt"
            if string.find(track_codec, "ass") ~= nil then
                subtitles_ext = ".ass"
            elseif string.find(track_codec, "pgs") ~= nil then
                subtitles_ext = ".sup"
            end

            if track_lang ~= nil and track_lang ~= "" then
                if track_title ~= nil and track_title ~= "" then
                    subtitles_ext = "." .. sanitize_filename(track_title) .. "." .. sanitize_filename(track_lang) .. subtitles_ext
                else
                    subtitles_ext = "." .. sanitize_filename(track_lang) .. subtitles_ext
                end
            elseif track_title ~= nil and track_title ~= "" then
                subtitles_ext = "." .. sanitize_filename(track_title) .. subtitles_ext
            end

            local target_dir = (not is_protocol(path) and dir_exists(dir)) and dir or TEMP_DIR
            local subtitles_file = utils.join_path(target_dir, fname .. subtitles_ext)

            if o.language == 'chs' then
                msg.info("正在导出当前字幕: " .. subtitles_file)
                mp.osd_message("正在导出当前字幕")
            else
                msg.info("Exporting selected subtitles: " .. subtitles_file)
                mp.osd_message("Exporting selected subtitles")
            end

            local args = {
                o.ffmpeg_path, "-y", "-hide_banner", "-loglevel", "error",
                "-i", video_file, "-map", index, "-vn", "-an", "-c:s", "copy",
                subtitles_file
            }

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
                if success and res and res.status == 0 then
                    if o.language == 'chs' then
                        msg.info("当前字幕已导出")
                        mp.osd_message("当前字幕已导出")
                    else
                        msg.info("Finished exporting subtitles")
                        mp.osd_message("Finished exporting subtitles")
                    end
                    mp.commandv("sub-add", subtitles_file)
                    mp.set_property("sub-visibility", "yes")
                else
                    if res and res.stderr and res.stderr ~= "" then
                        msg.error("ffmpeg stderr: " .. res.stderr)
                    end
                    if o.language == 'chs' then
                        msg.info("当前字幕导出失败")
                        mp.osd_message("当前字幕导出失败, 查看控制台获取更多信息.")
                    else
                        msg.info("Failed to export subtitles")
                        mp.osd_message("Failed to export subtitles, check console for more info.")
                    end
                end
            end)

            break
        end

        i = i + 1
    end
end

mp.register_script_message("export-selected-subtitles", export_selected_subtitles)
