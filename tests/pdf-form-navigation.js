(function () {
    var fields = JSON.parse(eoEngine.pdfFields());
    var required = fields.find(function (field) { return field.name === "Required name"; });
    var quantity = fields.find(function (field) { return field.name === "Quantity"; });
    if (!required || !required.required || !required.empty || required.page !== 0)
        throw Error("The required field is missing from the first page.");
    if (!quantity || quantity.page !== 1 || !(quantity.width > 0 && quantity.height > 0) ||
            !(quantity.x >= 0 && quantity.y >= 0) || !quantity.validation)
        throw Error("The rotated numeric field has invalid geometry or no validation marker.");
    var notes = JSON.parse(eoEngine.pdfAnnotations());
    if (!notes.some(function (note) { return note.page === 1 && note.text === "Annotation on a rotated page"; }))
        throw Error("The rotated annotation did not appear in the inspector.");
    return "Rotated PDF fields and annotations checked";
})();
