-- Wortfilter: defaults. All rule strings are UTF-8.
Wortfilter = Wortfilter or {}
Wortfilter.VERSION = "0.3.3"
Wortfilter.DEFAULT_RULES = {
    { pattern = "[Gg]([Oo][Tt][Tt])", replacement = "%1", usePattern = true, enabled = true },
    { pattern = "[Gg](ö[Tt][Tt])", replacement = "%1", usePattern = true, enabled = true },
    { pattern = "[Gg](Ö[Tt][Tt])", replacement = "%1", usePattern = true, enabled = true },
    { pattern = "[Hh]eilig", replacement = "Teilig", usePattern = true, enabled = true },
    { pattern = "[Ss]egen", replacement = "Wegen", usePattern = true, enabled = true },
    { pattern = "[Gg]ebet", replacement = "Debet", usePattern = true, enabled = true },
}
