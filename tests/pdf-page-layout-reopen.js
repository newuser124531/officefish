(function () {
    if (eoEngine.getPageWidth(0) <= eoEngine.getPageHeight(0))
        throw Error("The changed page rotation did not reopen.");
    return "PDF page layout reopened";
})();
