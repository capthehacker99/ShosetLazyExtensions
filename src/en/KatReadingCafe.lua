-- {"id":1263181274,"ver":"1.0.0","libVer":"1.0.0","author":"","repo":"","dep":[]}

--- Identification number of the extension.
--- Should be unique. Should be consistent in all references.
---
--- Required.
---
--- @type int
local id = 1263181274

--- Name of extension to display to the user.
--- Should match index.
---
--- Required.
---
--- @type string
local name = "Kat Reading Cafe"

--- Base URL of the extension. Used to open web view in Shosetsu.
---
--- Required.
---
--- @type string
local baseURL = "https://katreadingcafe.com/"

--- URL of the logo.
---
--- Optional, Default is empty.
---
--- @type string
local imageURL = "https://katreadingcafe.com/wp-content/uploads/2025/01/2717291-2-3-e1737942920628.png.webp"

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

--- Percent-encode a query string, using "+" for spaces.
---
--- @param str string The raw query.
--- @return string Encoded query.
local function urlEncode(str)
	str = str:gsub("\n", "\r\n")
	str = str:gsub("([^%w %-%_%.%~])", function(c)
		return ("%%%02X"):format(string.byte(c))
	end)
	return (str:gsub(" ", "+"))
end

--- Shrink the website url down. This is for space saving purposes.
---
--- Required.
---
--- @param url string Full URL to shrink.
--- @param _ int Either KEY_CHAPTER_URL or KEY_NOVEL_URL.
--- @return string Shrunk URL.
local function shrinkURL(url, _)
	return url:gsub(".-katreadingcafe%.com/", "")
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

--- Get a chapter passage based on its chapterURL.
---
--- Required.
---
--- @param chapterURL string The chapters shrunken URL.
--- @return string Strings in lua are byte arrays. If you are not outputting strings/html you can return a binary stream.
local function getPassage(chapterURL)
	local document = GETDocument(expandURL(chapterURL))

	--- Chapter page, extract info from it.
	local htmlElement = document:selectFirst(".epcontent")
	if not htmlElement then
		return nil
	end

	htmlElement:select("script, style, ins, iframe, .adsbygoogle, .code-block, .ep-disclaimer, .ckb-wrap, [aria-hidden=\"true\"]"):remove()
	return pageOfElem(htmlElement, true)
end

--- Load info on a novel.
---
--- Required.
---
--- @param novelURL string shrunken novel url.
--- @return NovelInfo
local function parseNovel(novelURL)
	local document = GETDocument(expandURL(novelURL))

	local img = document:selectFirst("div[itemprop=\"image\"] > .wp-post-image")
	img = img and img:attr("src") or imageURL

	local title = document:selectFirst("[itemprop=\"name\"].entry-title")
	title = title and title:text() or "UNKNOWN TITLE"

	local description = document:selectFirst("[itemprop=\"description\"].entry-content")
	description = description and description:text() or ""

	-- Chapters are listed newest first, so the counter is decremented to keep order ascending.
	local chapters = document:select(".eplisterfull > ul > li > a")
	local i = chapters:size() + 1

	return NovelInfo({
		title = title,
		imageURL = img,
		description = description,
		chapters = AsList(map(chapters, function(v)
			i = i - 1
			local chapterTitle = v:selectFirst(".epl-title")
			return NovelChapter {
				order = i,
				title = (chapterTitle and chapterTitle:text() or "UNKNOWN TITLE"),
				link = shrinkURL(v:attr("href"))
			}
		end))
	})
end

--- Load the newest series listing for a page.
---
--- Required.
---
--- @param data table Table containing the PAGE key.
--- @return Novel[] Novels on the page.
local function getListing(data)
	local page = data[PAGE]
	local document = GETDocument(expandURL("series/?page=" .. page .. "&order=update"))

	return AsList(mapNotNil(document:select("article.maindet > .inmain"), function(v)
		local titleEl = v:selectFirst("[itemprop=\"headline\"] > a")
		if not titleEl then
			return nil
		end
		local img = v:selectFirst("img.wp-post-image")
		return Novel {
			title = titleEl:text():gsub("[\r\n]", ""),
			link = shrinkURL(titleEl:attr("href")),
			imageURL = (img and img:attr("src") or imageURL)
		}
	end))
end

--- Search the website for novels.
---
--- Optional.
---
--- @param data table Table containing the QUERY and PAGE keys.
--- @return Novel[] Novels matching the query.
local function search(data)
	local page = data[PAGE]
	local query = data[QUERY]
	local document = GETDocument(expandURL("advanced-search/?ats_paged=" .. page .. "&ats_q=" .. urlEncode(query)))

	return AsList(mapNotNil(document:select(".ats-results > article"), function(v)
		local a = v:selectFirst("h2.ats-title > a")
		if not a then
			return nil
		end
		local img = v:selectFirst("img.ats-cover-img")
		return Novel {
			title = a:text():gsub("[\r\n]", ""),
			link = shrinkURL(a:attr("href")),
			imageURL = (img and img:attr("src") or imageURL)
		}
	end))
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
	hasCloudFlare = true,
	-- Optional values to change
	imageURL = imageURL,
	chapterType = chapterType,
	startIndex = startIndex,
}
