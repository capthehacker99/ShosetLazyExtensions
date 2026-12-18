-- {"id":2076896270,"ver":"1.0.0","libVer":"1.0.0","author":"","repo":"","dep":[]}
local dkjson = Require("dkjson")
--- Identification number of the extension.
--- Should be unique. Should be consistent in all references.
---
--- Required.
---
--- @type int
local id = 2076896270

--- Name of extension to display to the user.
--- Should match index.
---
--- Required.
---
--- @type string
local name = "Mistmint Haven"

--- Base URL of the extension. Used to open web view in Shosetsu.
---
--- Required.
---
--- @type string
local baseURL = "https://www.mistminthaven.com/"

--- URL of the logo.
---
--- Optional, Default is empty.
---
--- @type string
local imageURL = "https://www.mistminthaven.com/_next/image?url=%2Fimages%2Fmascot_mistmint.png&w=96&q=75"
--- ChapterType provided by the extension.
---
--- Optional, Default is STRING. But please do HTML.
---
--- @type ChapterType
local chapterType = ChapterType.HTML

--- Index that pages start with. For example, the first page of search is index 1.
---
--- Optional, Default is 1.
---
--- @type number
local startIndex = 1

--- Shrink the website url down. This is for space saving purposes.
---
--- Required.
---
--- @param url string Full URL to shrink.
--- @param _ int Either KEY_CHAPTER_URL or KEY_NOVEL_URL.
--- @return string Shrunk URL.
local function shrinkURL(url, _)
    return url:gsub(".-mistminthaven%.com/", "")
end

--- Expand a given URL.
---
--- Required.
---
--- @param url string Shrunk URL to expand.
--- @param _ int Either KEY_CHAPTER_URL or KEY_NOVEL_URL.
--- @return string Full URL.
local function expandURL(url, _)
	return baseURL .. url
end

local function urlEncode(str)
    if str then
        str = str:gsub("\n", "\r\n")
        str = str:gsub("([^%w %-%_%.%~])", function(c)
            return ("%%%02X"):format(string.byte(c))
        end)
        str = str:gsub(" ", "+")
    end
    return str
end

--- Get a chapter passage based on its chapterURL.
---
--- Required.
---
--- @param chapterURL string The chapters shrunken URL.
--- @return string Strings in lua are byte arrays. If you are not outputting strings/html you can return a binary stream.
local function getPassage(chapterURL)
	local document = GETDocument(expandURL("novels/" .. chapterURL))
    local best;
    local best_score = -1000
    map(document:select("script"), function(val)
        local a = tostring(val)
        local score = 0
        if a:find("%.js") then
            score = score - 1
        end
        if a:find("%{") then
            score = score - 1
        end
        if a:find(":%[") then
            score = score - 1
        end
        if a:find(" the ") then
            score = score + 1
        end
        if score > best_score then
            best = a:sub(32, #a - 12)
            best_score = score
        end
    end)
    if not best then
        error("Passage content not found")
    end
    local stripped_result = dkjson.decode("{\"text\":\"" .. best .. "\"}")
    if stripped_result then
        best = stripped_result.text
    end
    return pageOfElem(Document("<body>" .. best .. "</body>"):selectFirst("body"), true)
end

--- Load info on a novel.
---
--- Required.
---
--- @param novelURL string shrunken novel url.
--- @return NovelInfo
local function parseNovel(novelURL)
    local novel_data = dkjson.GET("https://api.mistminthaven.com/api/novel/slug/" .. novelURL)
    local chapters_data = dkjson.GET("https://api.mistminthaven.com/api/novels/slug/" .. novelURL .. "/chapters")
    if not novel_data or not novel_data.data then
        error("No novel data")
    end
    if not chapters_data or not chapters_data.data then
        error("No chapter data")
    end
    local chapters = {}
    for i, volume in next, chapters_data.data do
        for j, chapter in next, volume.chapters do
            table.insert(chapters, NovelChapter {
                order = i * 100000 + j,
                title = chapter.title or (i .. " - " .. chapter.slug),
                link = novelURL .. "/" .. chapter.slug
            })
        end
    end
	return NovelInfo({
        title = novel_data.data.title,
        imageURL = novel_data.data.avatarUrl,
        description = novel_data.data.description,
        chapters = AsList(chapters)
    })
end

local function getListing(data)
    local novel_data = dkjson.GET("https://api.mistminthaven.com/api/novel?limit=100&category=all&genres=&excludeGenres=&sort=latest&skipPage=" .. (data[PAGE] - 1))
    local novels = {}
    for _, v in next, novel_data.data do
        table.insert(novels, Novel {
            title = v.title,
            link = v.slug,
            imageURL = v.avatarUrl
        })
    end
    return AsList(novels)
end

local function search(data)
    local page = data[PAGE]
    local query = data[QUERY]
    local novel_data = dkjson.GET("https://api.mistminthaven.com/api/novel?limit=100&category=all&genres=&excludeGenres=&sort=latest&keyword=" .. urlEncode(query) .. "&skipPage=" .. (data[PAGE] - 1))
    local novels = {}
    for _, v in next, novel_data.data do
        table.insert(novels, Novel {
            title = v.title,
            link = v.slug,
            imageURL = v.avatarUrl
        })
    end
    return AsList(novels)
end

-- Return all properties in a lua table.
return {
	-- Required
	id = id,
	name = name,
	baseURL = baseURL,
	listings = {
        Listing("Default", true, getListing)
    }, -- Must have at least one listing
	getPassage = getPassage,
	parseNovel = parseNovel,
	shrinkURL = shrinkURL,
	expandURL = expandURL,
    hasSearch = true,
    isSearchIncrementing = true,
    search = search,
	imageURL = imageURL,
	chapterType = chapterType,
	startIndex = startIndex,
}
