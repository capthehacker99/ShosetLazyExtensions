-- {"id":891819725,"ver":"1.0.1","libVer":"1.0.0","author":"","repo":"","dep":[]}

local id = 891819725
local name = "FuckNovelPia"
local baseURL = "https://fucknovelpia.com/"
local imageURL = "https://fucknovelpia.com/apple-touch-icon.png"
local chapterType = ChapterType.HTML
local startIndex = 1

--- Encode a string for use in a query parameter.
---
--- @param str string Value to encode.
--- @return string Encoded value.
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

--- Shrink the website url down. This is for space saving purposes.
---
--- Required.
---
--- @param url string Full URL to shrink.
--- @param _ int Either KEY_CHAPTER_URL or KEY_NOVEL_URL.
--- @return string Shrunk URL.
local function shrinkURL(url, _)
	return url:gsub(".-fucknovelpia.com/", ""):gsub("^/", "")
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

--- Map the site status text onto a NovelStatus.
---
--- @param value string Status text from the site.
--- @return NovelStatus Mapped status.
local function toNovelStatus(value)
	local text = (value or ""):lower()
	if text:find("ongoing") or text:find("publishing") then
		return NovelStatus.PUBLISHING
	elseif text:find("completed") or text:find("complete") then
		return NovelStatus.COMPLETED
	elseif text:find("hiatus") or text:find("paused") then
		return NovelStatus.PAUSED
	end
	return NovelStatus.UNKNOWN
end

--- Body of a chapter. The reader markup wraps the title in an <h2> followed
--- by <p> paragraphs, so the whole node can be shown directly.
---
--- Required.
---
--- @param chapterURL string Shrunk chapter URL.
--- @return string Chapter HTML.
local function getPassage(chapterURL)
	local url = expandURL(chapterURL)
	local document = GETDocument(url)
	local content = document:selectFirst("#reader, .reader")
	if not content then
		return ""
	end
	return pageOfElem(content, true)
end

--- Load info on a novel.
---
--- Required.
---
--- @param novelURL string Shrunk novel URL.
--- @return NovelInfo
local function parseNovel(novelURL)
	local url = expandURL(novelURL)
	local document = GETDocument(url)

	local titleEl = document:selectFirst(".novel-title")
	local title = titleEl and titleEl:text() or ""
	if title == "" then
		local metaTitle = document:selectFirst("meta[property=\"og:title\"]")
		title = metaTitle and metaTitle:attr("content") or ""
	end

	local coverEl = document:selectFirst(".novel-hero__cover img")
	local coverURL = coverEl and coverEl:attr("src") or ""

	local descEl = document:selectFirst(".novel-hero__desc .novel-desc-clamp")
	local description = descEl and descEl:text() or ""
	if description == "" then
		local metaDesc = document:selectFirst("meta[property=\"og:description\"]")
		description = metaDesc and metaDesc:attr("content") or ""
	end

	local authors = {}
	local authorEl = document:selectFirst(".novel-by a")
	if authorEl then
		table.insert(authors, authorEl:text())
	end

	local statusEl = document:selectFirst(".novel-meta-line .status-badge")
	local status = toNovelStatus(statusEl and statusEl:text() or "")

	local tags = {}
	map(document:select(".novel-tags a"), function(v)
		local text = v:text():gsub("^#", "")
		if text ~= "" then
			table.insert(tags, text)
		end
	end)

	local chapters = mapNotNil(document:select("#chapter-list a[data-ch-key]"), function(v)
		local href = v:attr("href")
		if not href or href == "" then
			return
		end
		local titleEl = v:selectFirst(".chapter-item-main")
		local order = tonumber(v:attr("data-ch-num"))
		return NovelChapter {
			order = order,
			title = titleEl and titleEl:text() or v:text(),
			link = shrinkURL(href)
		}
	end)

	return NovelInfo({
		title = title,
		imageURL = coverURL,
		description = description,
		authors = AsList(authors),
		status = status,
		tags = AsList(tags),
		chapters = AsList(chapters)
	})
end

--- List recently updated novels.
---
--- Required.
---
--- @param data table Listing data provided by Shosetsu.
--- @return Novel[]
local function getListing(data)
	local document = GETDocument(expandURL("updates.php"))
	return map(document:select("tr.rt-item-row"), function(v)
		local link = v:selectFirst(".rt-series__link")
		local img = v:selectFirst(".rt-thumb")
		local titleEl = v:selectFirst(".rt-title")
		return Novel {
			title = titleEl and titleEl:text() or "",
			link = shrinkURL(link:attr("href")),
			imageURL = img and img:attr("src") or ""
		}
	end)
end

--- Search for novels.
---
--- Optional.
---
--- @param data table Search data provided by Shosetsu, contains QUERY and PAGE.
--- @return Novel[]
local function search(data)
	local page = data[PAGE]
	local query = urlEncode(data[QUERY])
	local document = GETDocument(expandURL("search.php?q=" .. query .. "&page=" .. page))
	return mapNotNil(document:select("li.book.card-book"), function(v)
		local link = v:selectFirst("a")
		if not link then
			return
		end
		local img = v:selectFirst(".book__cover img")
		local titleEl = v:selectFirst(".book__title")
		return Novel {
			title = titleEl and titleEl:text() or link:text(),
			link = shrinkURL(link:attr("href")),
			imageURL = img and img:attr("src") or ""
		}
	end)
end

return {
	id = id,
	name = name,
	baseURL = baseURL,
	listings = {
		Listing("Updates", false, getListing)
	},
	getPassage = getPassage,
	parseNovel = parseNovel,
	shrinkURL = shrinkURL,
	expandURL = expandURL,
	hasSearch = true,
	hasCloudFlare = true,
	isSearchIncrementing = true,
	search = search,
	imageURL = imageURL,
	chapterType = chapterType,
	startIndex = startIndex,
}
