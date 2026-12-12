.pragma library

var themes = [
    {
        "id": "R1999_1",
        "name": "R1999 1",
        "still": "assets/R1999_1-preview.jpg",
        "video": "assets/R1999_1-bg.mp4"
    },
    {
        "id": "R1999_2",
        "name": "R1999 2",
        "still": "assets/R1999_2-preview.jpg",
        "video": "assets/R1999_2-bg.mp4"
    },
    {
        "id": "clockwork/neo-orbital",
        "name": "Clockwork / Neo Orbital",
        "still": "assets/clockwork-neo-orbital-bg.png",
        "video": ""
    },
    {
        "id": "dog-samurai",
        "name": "Dog Samurai",
        "still": "assets/dog-samurai-preview.jpg",
        "video": "assets/dog-samurai-bg.mp4"
    },
    {
        "id": "enfield",
        "name": "Enfield",
        "still": "assets/enfield-preview.jpg",
        "video": "assets/enfield-bg.mp4"
    },
    {
        "id": "field",
        "name": "Field",
        "still": "assets/field-bg.png",
        "video": ""
    },
    {
        "id": "forest",
        "name": "Forest",
        "still": "assets/forest-preview.jpg",
        "video": "assets/forest-bg.mp4"
    },
    {
        "id": "girl-coffee",
        "name": "Girl Coffee",
        "still": "assets/girl-coffee-bg.png",
        "video": ""
    },
    {
        "id": "girl-pillow",
        "name": "Girl Pillow",
        "still": "assets/girl-pillow-bg.png",
        "video": ""
    },
    {
        "id": "last-of-us",
        "name": "Last Of Us",
        "still": "assets/last-of-us-preview.jpg",
        "video": "assets/last-of-us-bg.mp4"
    },
    {
        "id": "man-bicycle",
        "name": "Man Bicycle",
        "still": "assets/man-bicycle-bg.png",
        "video": ""
    },
    {
        "id": "material-you",
        "name": "Material You",
        "still": "assets/material-you-bg.png",
        "video": ""
    },
    {
        "id": "material-you-dark",
        "name": "Material You Dark",
        "still": "assets/material-you-dark-bg.png",
        "video": ""
    },
    {
        "id": "nier-automata",
        "name": "NieR:Automata",
        "still": "assets/nier-automata-bg.png",
        "video": ""
    },
    {
        "id": "ninesols",
        "name": "Ninesols",
        "still": "assets/ninesols-bg.png",
        "video": ""
    },
    {
        "id": "ninja_gaiden",
        "name": "Ninja Gaiden",
        "still": "assets/ninja_gaiden-bg.png",
        "video": ""
    },
    {
        "id": "pixel-coffee",
        "name": "Pixel Coffee",
        "still": "assets/pixel-coffee-preview.jpg",
        "video": "assets/pixel-coffee-bg.mp4"
    },
    {
        "id": "pixel-cyberpunk",
        "name": "Pixel Cyberpunk",
        "still": "assets/pixel-cyberpunk-preview.jpg",
        "video": "assets/pixel-cyberpunk-bg.mp4"
    },
    {
        "id": "pixel-dusk-city",
        "name": "Pixel Dusk City",
        "still": "assets/pixel-dusk-city-preview.jpg",
        "video": "assets/pixel-dusk-city-bg.mp4"
    },
    {
        "id": "pixel-emerald",
        "name": "Pixel Emerald",
        "still": "assets/pixel-emerald-preview.jpg",
        "video": "assets/pixel-emerald-bg.mp4"
    },
    {
        "id": "pixel-hollowknight",
        "name": "Pixel Hollowknight",
        "still": "assets/pixel-hollowknight-preview.jpg",
        "video": "assets/pixel-hollowknight-bg.mp4"
    },
    {
        "id": "pixel-munchlax",
        "name": "Pixel Munchlax",
        "still": "assets/pixel-munchlax-preview.jpg",
        "video": "assets/pixel-munchlax-bg.mp4"
    },
    {
        "id": "pixel-night-city",
        "name": "Pixel Night City",
        "still": "assets/pixel-night-city-preview.jpg",
        "video": "assets/pixel-night-city-bg.mp4"
    },
    {
        "id": "pixel-rainyroom",
        "name": "Pixel Rainyroom",
        "still": "assets/pixel-rainyroom-preview.jpg",
        "video": "assets/pixel-rainyroom-bg.mp4"
    },
    {
        "id": "pixel-sakura",
        "name": "Pixel Sakura",
        "still": "assets/pixel-sakura-preview.jpg",
        "video": "assets/pixel-sakura-bg.mp4"
    },
    {
        "id": "pixel-skyscrapers",
        "name": "Pixel Skyscrapers",
        "still": "assets/pixel-skyscrapers-preview.jpg",
        "video": "assets/pixel-skyscrapers-bg.mp4"
    },
    {
        "id": "pixel-waterfall",
        "name": "Pixel Waterfall",
        "still": "assets/pixel-waterfall-preview.jpg",
        "video": "assets/pixel-waterfall-bg.mp4"
    },
    {
        "id": "star-rail",
        "name": "Star Rail",
        "still": "assets/star-rail-preview.jpg",
        "video": "assets/star-rail-bg.mp4"
    },
    {
        "id": "sword",
        "name": "Sword",
        "still": "assets/sword-preview.jpg",
        "video": "assets/sword-bg.mp4"
    },
    {
        "id": "winter",
        "name": "Winter",
        "still": "assets/winter-preview.jpg",
        "video": "assets/winter-bg.mp4"
    },
    {
        "id": "women-umbrella",
        "name": "Women Umbrella",
        "still": "assets/women-umbrella-bg.png",
        "video": ""
    },
    {
        "id": "wuwa",
        "name": "Wuwa",
        "still": "assets/wuwa-preview.jpg",
        "video": "assets/wuwa-bg.mp4"
    }
]
function find(id) {
    return themes.find(theme => theme.id === id) || themes.find(theme => theme.id === "nier-automata");
}
