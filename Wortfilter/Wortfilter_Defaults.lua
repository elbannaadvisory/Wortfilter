-- Wortfilter: defaults. All rule strings are UTF-8.
Wortfilter = Wortfilter or {}
Wortfilter.VERSION = "0.7.18"
Wortfilter.DEFAULT_RULES = {
    { pattern = "[Gg]([Oo][Tt][Tt])", replacement = "%1", usePattern = true, enabled = true },
    { pattern = "[Gg](ö[Tt][Tt])", replacement = "%1", usePattern = true, enabled = true },
    { pattern = "[Gg](Ö[Tt][Tt])", replacement = "%1", usePattern = true, enabled = true },
    { pattern = "[Hh]eilig", replacement = "Teilig", usePattern = true, enabled = true },
    { pattern = "[Ss]egen", replacement = "Wegen", usePattern = true, enabled = true },
    { pattern = "[Gg]ebet", replacement = "Debet", usePattern = true, enabled = true },
    { pattern = "[Uu][Nn][Tt][Oo][Tt]", replacement = "Untüt", usePattern = true, enabled = true },
    { pattern = "[Ss][Ee][Ee][Ll]", replacement = "Meel", usePattern = true, enabled = true },
    -- English equivalents, all ASCII case permutations.
    { pattern = "[Gg]([Oo][Dd])", replacement = "%1", usePattern = true, enabled = true },
    { pattern = "[Dd]([Ii][Vv][Ii][Nn])", replacement = "%1", usePattern = true, enabled = true },
    { pattern = "[Dd]([Ee][Ii][Tt])", replacement = "%1", usePattern = true, enabled = true },
    { pattern = "[Hh][Oo][Ll][Yy]", replacement = "Toly", usePattern = true, enabled = true },
    { pattern = "[Hh][Oo][Ll][Ii][Nn][Ee][Ss][Ss]", replacement = "Toliness", usePattern = true, enabled = true },
    { pattern = "[Ss][Aa][Cc][Rr][Ee][Dd]", replacement = "Tacred", usePattern = true, enabled = true },
    { pattern = "[Bb][Ll][Ee][Ss][Ss]", replacement = "Wless", usePattern = true, enabled = true },
    { pattern = "[Pp][Rr][Aa][Yy]", replacement = "Dray", usePattern = true, enabled = true },
    { pattern = "[Uu][Nn][Dd][Ee][Aa][Dd]", replacement = "Undeed", usePattern = true, enabled = true },
    { pattern = "[Ss][Oo][Uu][Ll]", replacement = "Moul", usePattern = true, enabled = true },
}
