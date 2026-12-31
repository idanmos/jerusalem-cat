package com.jerusalemcat.play

import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** Plan steps 4.3, 4.4 and 4.9: the city and its pins, the camera, the
 *  order of the menu buttons, the result, the loading prints, and the
 *  thinning of the city on the low level. */
class CityTest {
    private val city = City(
        File(System.getProperty("shared")!!).resolve("Data/City.json").readText(),
    )

    @Test
    fun theCityHasEveryPlaceOnce() {
        assertEquals(12, city.courses.size)
        assertEquals((0..11).toSet(), city.courses.map { it.number }.toSet())
        for (pin in city.courses) {
            assertTrue(pin.name.isNotBlank())
            assertTrue(pin.hint.isNotBlank())
            assertTrue(pin.hard in 1..3)
            assertTrue(pin.path.isNotEmpty())
        }
        assertEquals("Nahlaot", city.pin(1)!!.name)
        assertNull(city.pin(Places.ROAMING))
        assertEquals(city.roaming, city.at(Places.ROAMING))
    }

    @Test
    fun everyBuiltPlaceOpensAndTheRoamingDoesNotYet() {
        for (number in 0..11) assertTrue("$number", Places.ready(number))
        assertFalse(Places.ready(Places.ROAMING))
        // The order of a visit, from 1, is Save.order; the roaming has no number.
        assertEquals(1, Places.orderOf(Save.order[0]))
        assertEquals(12, Places.orderOf(Save.order[11]))
        assertNull(Places.orderOf(Places.ROAMING))
    }

    @Test
    fun theRealPlacesAreOneThenSevenFiveTwo() {
        // The plan's order of the places, and the pictures each is dressed
        // in, as World.swift names them: Nahlaot's map is the shared one.
        assertEquals(setOf(1, 7, 5, 2), Places.real)
        for (number in Places.real) assertTrue("$number", Places.ready(number))
        assertEquals("Places/1", Places.sheet(1))
        assertEquals("ground_map", Places.map(1))
        assertEquals("Places/7", Places.sheet(7))
        assertEquals("Places/7map", Places.map(7))
        assertEquals("Places/5map", Places.map(5))
        assertEquals("Places/2map", Places.map(2))
    }

    @Test
    fun nextIsTheFirstBuiltPlaceNotYetHome() {
        val save = Save()
        assertEquals(Save.order[0], Places.next(save))
        save.places[Save.order[0]] = Save.Place(time = 60.0)
        assertEquals(Save.order[1], Places.next(save))
        for (number in Save.order) save.places[number] = Save.Place(time = 60.0)
        assertEquals(Save.order[0], Places.next(save)) // all home: round again
        // A place that is not built is skipped, however early it stands.
        val onlyOne = Save()
        assertEquals(1, Places.next(onlyOne, built = setOf(1)))
        assertEquals(1, Places.next(onlyOne, built = emptySet()))
    }

    @Test
    fun steppingWalksTheVisitAndWraps() {
        assertEquals(Save.order[1], Places.step(Save.order[0], 1))
        assertEquals(Places.ROAMING, Places.step(Save.order[11], 1))
        assertEquals(Save.order[0], Places.step(Places.ROAMING, 1))
        assertEquals(Places.ROAMING, Places.step(Save.order[0], -1))
    }

    @Test
    fun theCameraSeesThePlaceItWasSentTo() {
        val camera = CityCamera(city.at(1), far = 24f, aspect = 0.5f)
        camera.go(to = city.at(1))
        repeat(240) { camera.update(1f / 60f, held = false) }
        assertFalse(camera.moving)
        val seen = camera.seen(city.at(1))!!
        assertEquals(0.5f, seen.x, 0.02f)
        assertEquals(0.5f, seen.y, 0.02f)
        assertTrue(Places.onScreen(seen))
        assertFalse(Places.onScreen(null))
        assertFalse(Places.onScreen(V2(1.5f, 0.5f)))
        // Behind the camera is not seen.
        assertNull(camera.seen(camera.position + V3(0f, 10f, 10f)))
    }

    @Test
    fun panAndZoomStayInTheCity() {
        val camera = CityCamera(city.at(1), far = 24f, aspect = 2f)
        repeat(50) { camera.pan(V2(1f, 1f)) }
        repeat(50) { camera.zoom(0.5f) }
        repeat(600) { camera.update(1f / 60f, held = true) }
        assertTrue(camera.far <= 28f + 0.01f) // a wide picture sees no farther
        repeat(50) { camera.zoom(2f) }
        repeat(600) { camera.update(1f / 60f, held = true) }
        assertTrue(camera.far >= 4f - 0.01f)
    }

    @Test
    fun theMenusKeepTheIPhonesButtonsInItsOrder() {
        assertEquals(
            listOf(
                MenuChoice.resume, MenuChoice.again,
                MenuChoice.stick, MenuChoice.swipe, MenuChoice.tilt,
                MenuChoice.map,
            ),
            Menus.choices(Screen.paused, tiltIsThere = true),
        )
        assertEquals(
            listOf(MenuChoice.again, MenuChoice.stick, MenuChoice.swipe, MenuChoice.map),
            Menus.choices(Screen.out, tiltIsThere = false),
        )
        assertEquals(
            listOf(MenuChoice.onward, MenuChoice.again),
            Menus.choices(Screen.result, tiltIsThere = true),
        )
        assertTrue(Menus.choices(Screen.map, tiltIsThere = true).isEmpty())
        assertEquals(Save.Steering.tilt, Menus.steeringOf(MenuChoice.tilt))
        assertNull(Menus.steeringOf(MenuChoice.map))
    }

    @Test
    fun theResultNamesARecordOnlyWhenItIsOne() {
        assertEquals("0:00", Result.clock(0.0))
        assertEquals("1:05", Result.clock(65.9))
        assertEquals("12:34", Result.clock(754.0))
        val first = Result(0b101, 3, 5, 40, 65.0, golden = true, first = true, best = true)
        assertFalse(first.newRecord)
        assertTrue(first.copyBest().newRecord)
    }

    private fun Result.copyBest(): Result =
        Result(kittens, lanterns, lanternsInAll, poms, time, golden, first = false, best = true)

    @Test
    fun comingHomeKeepsTheBestAndSaysWhatItWas() {
        val save = Save()
        val (first, best) = save.home(1, time = 90.0, kittens = 0b001, lanterns = 2, poms = 30, golden = false)
        assertTrue(first); assertTrue(best)
        val (firstAgain, bestAgain) =
            save.home(1, time = 100.0, kittens = 0b010, lanterns = 1, poms = 50, golden = true)
        assertFalse(firstAgain); assertFalse(bestAgain)
        val place = save.places[1]!!
        assertEquals(90.0, place.time!!, 0.001)
        assertEquals(0b011, place.kittens)
        assertEquals(2, place.lanterns)
        assertEquals(50, place.poms)
        assertTrue(place.golden)
        val (_, bestAtLast) = save.home(1, time = 80.0, kittens = 0, lanterns = 0, poms = 0, golden = false)
        assertTrue(bestAtLast)
        assertEquals(80.0, save.places[1]!!.time!!, 0.001)
    }

    @Test
    fun thePrintsLightOneAfterTheOther() {
        assertEquals(0, Loading.litCount(0.0))
        assertEquals(9, Loading.litCount(1.0))
        var before = -1
        for (step in 0..20) {
            val lit = Loading.litCount(step / 20.0)
            assertTrue(lit >= before)
            before = lit
        }
        assertEquals(0, Loading.litCount(-1.0))
        assertEquals(9, Loading.litCount(2.0))
    }

    @Test
    fun thinningKeepsTheLandAndTheNearestHouses() {
        val pieces = listOf(
            CityThinning.Piece("city.far.land", 148_522, V3(0f, 0f, 0f)),
            CityThinning.Piece("city.far.606", 92_994, V3(30f, 0f, 30f)),
            CityThinning.Piece("city.far.706", 92_830, V3(1f, 0f, 1f)),
            CityThinning.Piece("city.far.707", 32_055, V3(2f, 0f, 2f)),
        )
        val eye = V3(0f, 10f, 5f)
        val low = CityThinning.select(pieces, eye, CityThinning.budget(low = true, middle = false))
        assertTrue(low[0]) // the land, always
        assertTrue(low[2]) // the nearest houses
        assertFalse(low[1]) // the far tile is given up on Low
        val spent = pieces.indices.filter { low[it] }.sumOf { pieces[it].triangles }
        assertTrue("spent $spent", spent <= 300_000)
        val high = CityThinning.select(pieces, eye, CityThinning.budget(low = false, middle = false))
        assertTrue(high.all { it })
        // The land alone over the budget is still kept whole.
        val tiny = CityThinning.select(pieces, eye, budget = 10)
        assertTrue(tiny[0])
        assertFalse(tiny[2])
    }
}
