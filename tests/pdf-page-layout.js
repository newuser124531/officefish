(function () {
    var count = eoEngine.getPageCount();
    var originalWidth = eoEngine.getPageWidth(0);
    var originalHeight = eoEngine.getPageHeight(0);
    eoEngine.insertPage(1);
    eoEngine.rotatePage(0, 90);
    eoEngine.moveOfficeFishPdfPage(0, 1);
    if (eoEngine.getPageCount() !== count + 1
            || Math.abs(eoEngine.getPageHeight(1) - originalWidth) > 0.1
            || Math.abs(eoEngine.getPageWidth(1) - originalHeight) > 0.1)
        throw Error("Inserting, rotating or moving the page failed.");
    eoEngine.deletePage(0);
    if (eoEngine.getPageCount() !== count || eoEngine.getPageWidth(0) <= eoEngine.getPageHeight(0))
        throw Error("The rotated page did not move when the blank page was removed.");
    return "PDF page layout edited";
})();
