// mapview draws a world from its seed as a PNG, to look at the land without a client.
package main

import (
	"flag"
	"image"
	"image/color"
	"image/png"
	"os"

	"godseed/server/worldmap"
)

func main() {
	seed := flag.Uint64("seed", 1, "world seed")
	out := flag.String("o", "map.png", "file to write")
	scale := flag.Float64("scale", 3, "pixels a tile")
	flag.Parse()
	m := worldmap.Generate(*seed)
	n := int(float64(2*m.Rad+2) * *scale)
	img := image.NewRGBA(image.Rect(0, 0, n, n))
	land := []color.RGBA{{122, 170, 90, 255}, {110, 140, 105, 255}, {214, 222, 230, 255}, {205, 180, 100, 255}, {90, 150, 80, 255}, {130, 175, 95, 255}}
	kind := map[int]color.RGBA{worldmap.Mountain: {80, 74, 72, 255}, worldmap.River: {60, 120, 200, 255}, worldmap.Bridge: {190, 130, 60, 255},
		worldmap.Ford: {130, 180, 220, 255}, worldmap.PassGap: {230, 60, 60, 255}, worldmap.GateGap: {255, 140, 0, 255}}
	mid := float64(n) / 2
	for y := range n {
		for x := range n {
			h := worldmap.At((float64(x)-mid) / *scale, (float64(y)-mid) / *scale)
			k := m.Kind(h)
			if k == worldmap.Void {
				img.Set(x, y, color.RGBA{25, 40, 70, 255})
				continue
			}
			c := land[worldmap.Sector(h)]
			if k == worldmap.Forest {
				c = color.RGBA{c.R / 2, uint8(int(c.G) * 2 / 3), c.B / 2, 255}
			}
			if v, ok := kind[k]; ok {
				c = v
			}
			img.Set(x, y, c)
		}
	}
	dot := []color.RGBA{{255, 255, 0, 255}, {160, 0, 160, 255}, {0, 255, 255, 255}, {255, 0, 0, 255}, {255, 0, 0, 255}, {255, 100, 0, 255}, {255, 255, 255, 255}}
	for _, s := range m.Sites {
		x, z := s.Pos.XZ()
		rad := 1
		if s.Kind > 1 {
			rad = 3
		}
		for dy := -rad; dy <= rad; dy++ {
			for dx := -rad; dx <= rad; dx++ {
				img.Set(int(mid+x**scale)+dx, int(mid+z**scale)+dy, dot[s.Kind])
			}
		}
	}
	f, err := os.Create(*out)
	if err != nil {
		panic(err)
	}
	defer f.Close()
	png.Encode(f, img)
}
