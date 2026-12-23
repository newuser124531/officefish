(function (editor, api) {
    function watermark() {
        var properties = api.asc_GetWatermarkProps();
        var type = properties.get_Type();
        return {text: type === Asc.c_oAscWatermarkType.Text ? properties.get_Text() || "" : "",
                present: type !== Asc.c_oAscWatermarkType.None};
    }

    editor.wordWatermark = function () {
        return JSON.stringify(watermark());
    };

    editor.openWordLink = function () {
        var items = api.getSelectedElements() || [];
        var document = api.WordControl.m_oLogicDocument;
        for (var index = 0; index < items.length; ++index) {
            if (items[index].get_ObjectType() !== Asc.c_oAscTypeSelectElement.Hyperlink)
                continue;
            var link = items[index].get_ObjectValue();
            var inner = link.get_InternalHyperlink ? link.get_InternalHyperlink() : null;
            var anchor = (link.get_Bookmark && link.get_Bookmark()) || (inner && inner.GetAnchor && inner.GetAnchor());
            var address = link.get_Value();
            if (address)
                return JSON.stringify({url: address + (anchor ? "#" + anchor : "")});
            if (link.is_TopOfDocument && link.is_TopOfDocument())
                document.MoveCursorToStartOfDocument();
            else if (anchor)
                document.GoToBookmark(anchor, false);
            else
                break;
            document.Document_UpdateSelectionState();
            var paragraph = document.GetCurrentParagraph();
            var at = paragraph && paragraph.Get_XYByContentPos(paragraph.Get_ParaContentPos(false, false));
            if (at)
                return JSON.stringify({page: at.PageNum, x: at.X || 0, y: at.Y || 0});
        }
        return "{}";
    };

    editor.setWordWatermark = function (text) {
        if (!text) {
            api.asc_WatermarkRemove();
            return;
        }
        var style = new Asc.CTextProp();
        style.put_FontFamily(new AscCommon.asc_CTextFontFamily({Name: "Liberation Sans", Index: -1}));
        style.put_FontSize(Math.max(36, Math.min(110, Math.floor(900 / Math.max(1, text.length)))));
        style.put_Color(AscCommon.CreateAscColorCustom(162, 162, 162));

        var properties = new Asc.CAscWatermarkProperties();
        properties.put_Api(api);
        properties.put_Type(Asc.c_oAscWatermarkType.Text);
        properties.put_Text(text);
        properties.put_IsDiagonal(true);
        properties.put_Opacity(128);
        properties.put_TextPr(style);
        api.asc_SetWatermarkProps(properties);
    };

    editor.setPictureWrap = function (mode) {
        var image = api.getSelectedElements().some(function (entry) {
            return entry.get_ObjectType() === Asc.c_oAscTypeSelectElement.Image;
        });
        if (!image)
            throw new Error("Select a picture first.");
        var properties = new Asc.asc_CImgProperty();
        properties.put_WrappingStyle(mode);
        api.ImgApply(properties);
    };

    editor.insertWordDrawing = function (file, widthPixels, heightPixels, width, height) {
        editor.insertImage(file, widthPixels, heightPixels);
        var properties = new Asc.asc_CImgProperty();
        properties.put_Width(width);
        properties.put_Height(height);
        properties.put_WrappingStyle(1);
        api.ImgApply(properties);
    };

    editor.restorePictureSize = function () {
        var selected = api.getSelectedElements() || [];
        var image = selected.some(function (entry) {
            if (entry.get_ObjectType() !== Asc.c_oAscTypeSelectElement.Image)
                return false;
            var item = entry.get_ObjectValue();
            return item && item.get_ImageUrl && item.get_ImageUrl();
        });
        if (!image)
            throw new Error("Select a picture to resize.");
        var size = api.get_OriginalSizeImage();
        var document = api.WordControl.m_oLogicDocument;
        var frame = document.GetPageContentFrame(document.CurPage);
        var width = size && size.get_ImageWidth(), height = size && size.get_ImageHeight();
        var factor = frame && Math.min(1, (frame.XLimit - frame.X) / width, (frame.YLimit - frame.Y) / height);
        if (!(width > 0 && height > 0 && factor > 0 && isFinite(width) && isFinite(height)))
            throw new Error("The original picture dimensions are unavailable.");
        var result = new Asc.asc_CImgProperty();
        result.put_Width(width * factor);
        result.put_Height(height * factor);
        api.ImgApply(result);
    };
    editor["insertWordSmartArt"] = function (type, name) {
        var types = Asc.c_oAscSmartArtTypes;
        if (!types || typeof types[type] !== "number" || !/^[A-Za-z0-9_-]+$/.test(name))
            throw new Error("This SmartArt layout is unavailable.");
        editor.insertSmartArt(types[type], name);
    };

    editor["applyWordChart"] = function (type, change) {
        var types = Asc.c_oAscChartTypeSettings;
        if (!types || typeof types[type] !== "number" || type === "unknown" || type === "comboCustom")
            throw new Error("This chart type is unavailable.");
        if (change)
            editor.setChartType(types[type]);
        else
            editor.insertChart(types[type]);
    };
})(eoEngine, Asc.editor);
