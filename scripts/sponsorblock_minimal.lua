-- sponsorblock_minimal.lua v 0.5.2 (fixed async & local-file safety)
--
-- This script skip/mute sponsored segments of YouTube and bilibili videos
-- using data from https://github.com/ajayyy/SponsorBlock
-- and https://github.com/hanydd/BilibiliSponsorBlock

local opt = require 'mp.options'
local utils = require 'mp.utils'

local options = {
    youtube_sponsor_server = "https://sponsor.ajay.app/api/skipSegments",
    bilibili_sponsor_server = "https://bsbsb.top/api/skipSegments",
    -- Categories to fetch
    -- Perform skip/mute/mark chapter based on the 'actionType' returned
    categories = '"sponsor"',
}

opt.read_options(options)

local ranges = nil
local video_id = nil
local sponsor_server = nil
local cache = {}
local mute = false
local ON = false
local load_seq = 0

local function is_url(str)
    return type(str) == "string" and (str:find("^https?://") ~= nil or str:find("^ytdl://") ~= nil)
end

local function fetch_ranges_async(url, seq, on_done)
    mp.command_native_async({
        name = "subprocess",
        capture_stdout = true,
        playback_only = true,
        args = {
            "curl", "-L", "-s", "-g",
            "--connect-timeout", "5",
            "--max-time", "10",
            "-H", "origin: mpv-script/sponsorblock_minimal",
            "-H", "x-ext-version: 0.5.1",
            url
        }
    }, function(success, res)
        if seq ~= load_seq then return end
        if not success or not res or res.status ~= 0 or not res.stdout or res.stdout == "" then
            return
        end
        local parsed = utils.parse_json(res.stdout)
        if type(parsed) == "table" and #parsed > 0 then
            on_done(parsed)
        end
    end)
end

local function make_chapter(segment_ranges)
    local all_chapters = mp.get_property_native("chapter-list") or {}
    local chapter_index = #all_chapters

    for _, v in pairs(segment_ranges) do
        if v.segment and v.segment[1] and v.segment[2] then
            chapter_index = chapter_index + 1
            all_chapters[chapter_index] = {
                title = v.category or ("Chapter " .. string.format("%02.f", chapter_index)),
                time = v.segment[1]
            }
            chapter_index = chapter_index + 1
            all_chapters[chapter_index] = {
                title = "normal",
                time = v.segment[2]
            }
        end
    end

    table.sort(all_chapters, function(a, b) return a['time'] < b['time'] end)
    mp.set_property_native("chapter-list", all_chapters)
end

local function skip_ads(_, pos)
    if pos ~= nil and ranges ~= nil then
        for _, v in pairs(ranges) do
            if v.segment and v.actionType == "skip" and v.segment[1] <= pos and v.segment[2] > pos then
                local time = math.floor(v.segment[2] - pos)
                mp.osd_message(string.format("[sponsorblock] skipping forward %ds", time))
                -- need to do the +0.01 otherwise mpv will start spamming skip sometimes
                mp.set_property("time-pos", v.segment[2] + 0.01)
            elseif v.segment and v.actionType == "mute" then
                if v.segment[1] <= pos and v.segment[2] >= pos then
                    cache[v.segment[2]] = nil
                    mp.set_property_bool("mute", true)
                elseif pos > v.segment[2] and not cache[v.segment[2]] and not mute then
                    cache[v.segment[2]] = true
                    mp.set_property_bool("mute", false)
                end
            end
        end
    end
end

local function file_loaded()
    load_seq = load_seq + 1
    local seq = load_seq
    cache = {}
    video_id = nil
    ranges = nil

    local video_path = mp.get_property("path", "")
    local video_referer = mp.get_property("http-header-fields", ""):match("[Rr]eferer:%s*([^,\r\n]+)") or ""
    local purl = mp.get_property("metadata/by-key/PURL", "")

    -- Only inspect network URLs or files with explicit YouTube/Bilibili PURL/referer metadata
    if not (is_url(video_path) or is_url(video_referer) or is_url(purl)) then
        return
    end

    local bilibili = video_path:match("bilibili%.com/video") or video_referer:match("bilibili%.com/video") or purl:match("bilibili%.com/video") or false
    mute = mp.get_property_bool("mute", false)

    local urls = {
        "ytdl://youtu%.be/([%w-_]+)",
        "ytdl://w?w?w?%.?youtube%.com/v/([%w-_]+)",
        "ytdl://w?w?w?%.?bilibili%.com/video/([%w-_]+)",
        "https?://youtu%.be/([%w-_]+)",
        "https?://w?w?w?%.?youtube%.com/v/([%w-_]+)",
        "https?://w?w?w?%.?youtube%.com/shorts/([%w-_]+)",
        "https?://w?w?w?%.?bilibili%.com/video/([%w-_]+)",
        "/watch.*[?&]v=([%w-_]+)",
        "/embed/([%w-_]+)",
        "^ytdl://([%w-_]+)$",
    }

    for _, pattern in ipairs(urls) do
        video_id = video_id or video_path:match(pattern) or video_referer:match(pattern) or purl:match(pattern)
        if video_id then break end
    end

    if not video_id or string.len(video_id) < 11 then
        video_id = nil
        return
    end

    if bilibili then
        sponsor_server = options.bilibili_sponsor_server
        video_id = string.sub(video_id, 1, 12)
    else
        sponsor_server = options.youtube_sponsor_server
        video_id = string.sub(video_id, 1, 11)
    end

    local url = ("%s?videoID=%s&categories=[%s]"):format(sponsor_server, video_id, options.categories)
    fetch_ranges_async(url, seq, function(fetched)
        ranges = fetched
        make_chapter(ranges)
        ON = true
        mp.observe_property("time-pos", "native", skip_ads)
    end)
end

local function end_file()
    load_seq = load_seq + 1
    if ON then
        mp.unobserve_property(skip_ads)
    end
    video_id = nil
    cache = {}
    ranges = nil
    ON = false
end

mp.register_event("file-loaded", file_loaded)
mp.register_event("end-file", end_file)
