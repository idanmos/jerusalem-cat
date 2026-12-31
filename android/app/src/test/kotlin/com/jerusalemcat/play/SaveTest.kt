package com.jerusalemcat.play

import java.io.File
import java.nio.file.Files
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/** Plan step 4.1: the same fields as Save.swift, a whole file or the old one, a broken one put aside. */
class SaveTest {
    private fun folder(): File = Files.createTempDirectory("save-test").toFile()

    @Test
    fun everyFieldSurvivesTheFile() {
        val file = File(folder(), "save.json")
        val save = Save(
            places = mutableMapOf(
                1 to Save.Place(time = 42.5, kittens = 0b101, lanterns = 3, poms = 87, golden = true),
                7 to Save.Place(kittens = 1),
            ),
            steering = Save.Steering.tilt,
            muted = true,
            taught = mutableSetOf(Save.Steering.stick, Save.Steering.swipe),
            view = Save.View.far,
            known = mutableListOf(2, 0, 5),
        )
        save.store(file)
        assertEquals(save, Save.load(file))
        // The names in the file are the Swift's, and a null is left out as it leaves it out.
        val text = file.readText()
        for (word in listOf("\"places\"", "\"1\"", "\"time\":42.5", "\"kittens\":5", "\"lanterns\":3",
            "\"poms\":87", "\"golden\":true", "\"steering\":\"tilt\"", "\"muted\":true",
            "\"taught\"", "\"view\":\"far\"", "\"known\":[2,0,5]")) {
            assertTrue("$word not in $text", text.contains(word))
        }
        assertFalse(text.contains("null"))
    }

    @Test
    fun anOldFileWithoutTheNewerFieldsStillOpens() {
        val file = File(folder(), "save.json")
        file.writeText("""{"places":{"4":{"time":61.0,"kittens":7,"lanterns":2,"poms":40,"golden":false}},"steering":"swipe","muted":false,"taught":["swipe"]}""")
        val save = Save.load(file)
        assertEquals(Save.Steering.swipe, save.steering)
        assertEquals(null, save.view)
        assertEquals(null, save.known)
        assertEquals(3, save.kittens)
        assertEquals(0, save.next) // 4 is done, so the order goes on to 0
    }

    @Test
    fun noFileIsANewGameSteeredAsTold() {
        val save = Save.load(File(folder(), "save.json"), first = Save.Steering.swipe)
        assertEquals(Save.Steering.swipe, save.steering)
        assertEquals(4, save.next)
    }

    @Test
    fun aFileThatCannotBeReadIsPutAsideNotWrittenOver() {
        val folder = folder()
        val file = File(folder, "save.json")
        file.writeText("{ this is not a save")
        val save = Save.load(file, first = Save.Steering.tilt)
        assertEquals(Save.Steering.tilt, save.steering)
        assertTrue(save.places.isEmpty())
        assertFalse("the broken file is moved, not left to be read again", file.exists())
        assertEquals("{ this is not a save", File(folder, "save.json.broken").readText())
        // And a new save can be written where it was.
        save.store(file)
        assertEquals(save, Save.load(file))
        assertEquals("{ this is not a save", File(folder, "save.json.broken").readText())
    }

    @Test
    fun storingReplacesWholeAndLeavesNothingBeside() {
        val folder = folder()
        val file = File(folder, "save.json")
        Save(steering = Save.Steering.stick).store(file)
        val before = file.readText()
        Save(steering = Save.Steering.tilt, muted = true).store(file)
        assertTrue(file.readText() != before)
        assertEquals(Save.Steering.tilt, Save.load(file).steering)
        assertFalse(File(folder, "save.json.tmp").exists())
        assertEquals(listOf("save.json"), folder.list()!!.sorted())
    }

    @Test
    fun homeKeepsTheBestOfEveryRun() {
        val save = Save()
        assertEquals(true to true, save.home(1, 50.0, kittens = 0b001, lanterns = 1, poms = 30, golden = false))
        assertEquals(false to false, save.home(1, 55.0, kittens = 0b010, lanterns = 0, poms = 12, golden = true))
        assertEquals(false to true, save.home(1, 48.0, kittens = 0, lanterns = 4, poms = 31, golden = false))
        val place = save.places[1]!!
        assertEquals(48.0, place.time!!, 0.0)
        assertEquals(2, place.found)
        assertEquals(4, place.lanterns)
        assertEquals(31, place.poms)
        assertTrue(place.golden)
        assertEquals(false to false, save.home(2, null, 0, 0, 0, false)) // not home: nothing is kept
        assertFalse(save.places.containsKey(2))
    }
}
