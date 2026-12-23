(function () {
    eoEngine.gotoSlide(0);
    const layouts = JSON.parse(eoEngine.previews("layouts"));
    if (!layouts.length || layouts.some(layout => layout.id < 0 || !layout.width || !layout.height))
        throw new Error("Slide layouts need renderable previews and valid IDs.");
    eoEngine.insertTable(2, 2, "");
    eoEngine.setFill("slide", {type:"solid", color:"E6F1F4"});
    eoEngine.setOfficeFishTransition({effect:"fade", direction:2, duration:500,
        onClick:true, timed:true, delay:2500, all:false});
    const transition = JSON.parse(eoEngine.getSlides())[0].transition;
    if (!transition || transition.duration !== 500 || !transition.after || transition.afterDuration !== 2500)
        throw new Error("Slide transition settings were not applied.");
    return "Slide offline tools checked";
})();
