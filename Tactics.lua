local _, BC = ...

-- a taktika rész átmenetileg ki van véve
function BC.BuildTactics(p)
  local big = p:CreateFontString(nil, "OVERLAY")
  big:SetFont("Fonts\\MORPHEUS.TTF", 52, "OUTLINE")
  big:SetPoint("CENTER", 0, 14)
  big:SetTextColor(0.98, 0.86, 0.52)
  big:SetText("Fejlesztés alatt")
  local small = BC.Text(p, "GameFontHighlightLarge", "CENTER", 0, -34)
  small:SetText("A taktika rész hamarosan visszatér.")
end
