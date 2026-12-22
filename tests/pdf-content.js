(function () {
    eoEngine.editPage(0);
    var page = Asc.editor.getPDFDoc().GetPageInfo(0);
    var box = page.drawings.filter(function (drawing) {
        var content = drawing.getDocContent && drawing.getDocContent();
        return content && content.GetText({ ParaSeparator: " " }).indexOf("OfficeFish") >= 0;
    })[0];
    if (!box)
        throw new Error("The PDF page did not produce an editable text box");
    box.Recalculate();
    var x = box.x + Math.min(15, box.extX / 2);
    var y = box.y + Math.min(2, box.extY / 2);
    eoEngine.mouse(0, 0, x, y, 1, false, false);
    eoEngine.mouse(2, 0, x, y, 1, false, false);
    eoEngine.keyDown(36, false, true);
    eoEngine.commitText("OfficeFish PDF test ");
    if (box.getDocContent().GetText({ ParaSeparator: " " }).indexOf("OfficeFish PDF test") < 0)
        throw new Error("The text box did not take the edit");
    return "OfficeFish page content edited";
})();
