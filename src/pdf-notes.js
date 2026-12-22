// Extends the pinned Euro-Office PDF engine with operations on existing notes.
(function (engine, api) {
    "use strict";

    const doc = api.getPDFDoc();

    function notes() {
        return JSON.parse(engine.getComments());
    }

    function noteById(id) {
        return notes().find(note => note.id === String(id));
    }

    engine.officeFishEditNote = function (id, text) {
        const annotation = doc.annots.find(item => String(item.GetId()) === String(id));
        const data = annotation && annotation.GetAscCommentData && annotation.GetAscCommentData();
        if (!data)
            throw new Error("This PDF note is no longer available.");
        data.asc_putText(text);
        api.asc_changeComment(annotation.GetId(), data);
        const updated = noteById(id);
        if (!updated || updated.text !== text)
            throw new Error("The PDF note could not be edited.");
    };

    engine.officeFishDeleteNote = function (id) {
        const annotation = doc.annots.find(item => String(item.GetId()) === String(id));
        if (annotation && noteById(id))
            engine.deleteComment(annotation.GetId());
        if (noteById(id))
            throw new Error("The PDF note could not be deleted.");
    };

    engine.officeFishAddNote = function (text, page, x, y) {
        const before = notes();
        if (page !== undefined) {
            const viewer = api.DocumentRenderer;
            doc.SetMouseDownObject(null);
            viewer.file.removeSelection();
            engine.setCurrentPage(page);
            // A move sets the engine's note anchor without clicking a form field or link.
            engine.mouse(1, page, x, y, 1, false, false);
        } else if (!api.DocumentRenderer.file.isSelectionUse() || doc.activeDrawing) {
            throw new Error("Select PDF text first.");
        }
        engine.addComment(text);
        if (!notes().some(note => note.text === text && !before.some(old => old.id === note.id)))
            throw new Error("The PDF note could not be added.");
    };
})(window.eoEngine, window.Asc.editor);
