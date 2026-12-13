.pragma library
// Every ASCII scene, in the order the settings list them. A scene is { full, cols, rows, fps, init(), frame(n) -> string }; see h.js.
.import "donut.js" as Donut
.import "rain.js" as Rain
.import "life.js" as Life
.import "aurora.js" as Aurora
.import "fish.js" as Fish
.import "fire.js" as Fire
.import "cat.js" as Cat
.import "cup.js" as Cup
.import "glory.js" as Glory
.import "starfield.js" as Starfield
.import "snake.js" as Snake
.import "pong.js" as Pong
.import "ocean.js" as Ocean
.import "city.js" as City
.import "rocket.js" as Rocket
.import "tunnel.js" as Tunnel
.import "spiro.js" as Spiro
.import "snow.js" as Snow
.import "rainwin.js" as Rainwin
.import "dvd.js" as Dvd
.import "lava.js" as Lava
.import "ant.js" as Ant
.import "maze.js" as Maze
.import "hacker.js" as Hacker
.import "bonsai.js" as Bonsai
.import "pipes.js" as Pipes
.import "clock.js" as Clock

function build() {
    return {
        donut: Donut.make(), rain: Rain.make(), life: Life.make(), aurora: Aurora.make(), fish: Fish.make(), fire: Fire.make(),
        cat: Cat.make(), cup: Cup.make(), glory: Glory.make(), starfield: Starfield.make(), snake: Snake.make(), pong: Pong.make(),
        ocean: Ocean.make(), city: City.make(), rocket: Rocket.make(), tunnel: Tunnel.make(), spiro: Spiro.make(), snow: Snow.make(),
        rainwin: Rainwin.make(), dvd: Dvd.make(), lava: Lava.make(), ant: Ant.make(), maze: Maze.make(), hacker: Hacker.make(),
        bonsai: Bonsai.make(), pipes: Pipes.make(), clock: Clock.make()
    }
}

// what the settings call each scene
function titles() {
    return {
        donut: "Donut", rain: "Code rain", life: "Life", aurora: "Aurora", fish: "Fish tank", fire: "Campfire", cat: "Cat", cup: "Coffee", glory: "GLORY",
        starfield: "Starfield", snake: "Snake", pong: "Pong", ocean: "Ocean", city: "City", rocket: "Rocket", tunnel: "Tunnel", spiro: "Spirograph",
        snow: "Snow", rainwin: "Rain on glass", dvd: "Bouncing logo", lava: "Lava lamp", ant: "Langton's ant", maze: "Maze", hacker: "Hacker",
        bonsai: "Bonsai", pipes: "Pipes", clock: "Clock"
    }
}
