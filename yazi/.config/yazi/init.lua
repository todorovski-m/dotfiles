require("full-border"):setup()

require("git"):setup {
	-- Order of status signs showing in the linemode
	order = 1500,
}

-- Count folders visited in yazi towards the zoxide ranking
require("zoxide"):setup {
	update_db = true,
}

-- Save and load sets of tabs (keys under W); nothing is loaded automatically
require("projects"):setup {}
