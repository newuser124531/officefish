function visibleSlides(count, metadata) {
    var slides = []
    for (var index = 0; index < count; ++index) {
        if (!metadata[index] || !metadata[index].hidden)
            slides.push(index)
    }
    return slides
}

function startPosition(slides, currentSlide) {
    for (var position = 0; position < slides.length; ++position) {
        if (slides[position] >= currentSlide)
            return position
    }
    return slides.length - 1
}
