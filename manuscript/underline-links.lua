-- underline every link in the PDF and Word versions of the manuscript
function Link(el)
  if FORMAT:match("latex") then
    local content = { pandoc.RawInline("latex", "\\uline{") }
    for _, inline in ipairs(el.content) do table.insert(content, inline) end
    table.insert(content, pandoc.RawInline("latex", "}"))
    el.content = content
  else
    el.content = { pandoc.Underline(el.content) }
  end
  return el
end
