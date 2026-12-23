(function () {
    const rows = [["Product", "Amount"], ["Zebra", "2"], ["Apricot", "3"], ["Mango", "4"]];
    rows.forEach(function (row, r) {
        row.forEach(function (value, c) {
            eoEngine.selectCells(c, r, c, r);
            eoEngine.setCellText(value);
        });
    });
    eoEngine.selectCells(0, 0, 1, 3);
    eoEngine.officeFishSort([{column:0, descending:false}], true);
    eoEngine.selectCells(0, 1, 0, 1);
    if (JSON.parse(eoEngine.getState()).sheet.text !== "Apricot")
        throw new Error("Sorting did not keep headings and move data rows.");
    eoEngine.selectCells(0, 0, 1, 3);
    eoEngine.officeFishAutoFilter("toggle");
    eoEngine.selectCells(1, 1, 1, 3);
    eoEngine.officeFishDataValidation({kind:"whole", operator:"between", first:"1", last:"10", allowBlank:false});
    eoEngine.officeFishDefineName("TestAmounts");
    const data = JSON.parse(eoEngine.officeFishWorkbookData());
    if (!data.autoFilter || !data.names.some(name => name.name === "TestAmounts"))
        throw new Error("AutoFilter and workbook-defined names must be available in the editor.");
    return "Workbook offline tools checked";
})();
