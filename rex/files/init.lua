-- One click opens: a folder in the list, a file in the editor.
function Entity:click(event, up)
	if up or event.is_middle then return end
	ya.emit("reveal", { self._file.url })
	ya.emit(self._file.cha.is_dir and "enter" or "open", { hovered = true })
end
