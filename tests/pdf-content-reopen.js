(function () {
    eoEngine.find("OfficeFish PDF test", true, false, true);
    var state = JSON.parse(eoEngine.getState());
    eoEngine.endFind();
    if (!state.search || state.search.count < 1)
        throw new Error("The saved PDF did not contain the inserted text");
    return "OfficeFish page content reopened";
})();
