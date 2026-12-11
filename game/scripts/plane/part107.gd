class_name Part107
extends RefCounted
## The FAA's Part 107 test (docs/BACKLOG.md A20, docs/DRONE_PLAN.md): a drone's pilot needs a
## remote pilot certificate, and the test for it is 60 questions, 70% to pass, $175 a try at
## a testing center. Here it's ASK of QUESTIONS (the rules of 14 CFR Part 107, and the weather,
## airspace and spraying a spray drone's pilot meets), PASS of them right (70%), FEE a try out
## of your farm's bank. Passing it's kept in the records beside the crop duster's and opens
## the hangar's drones. (The real test makes you wait 14 days after a fail; here you can try
## again straight away, for another $175.)

const ASK := 10
const PASS := 7
const FEE := 175.0
const KEY := "part107"  ## in the records (DusterRecords.SECTION): the day it was passed
## [the question, the right answer, two wrong ones, why].
const QUESTIONS := [
	["The highest you may fly under Part 107, away from any tall structure?", "400 ft above the ground",
		"500 ft above the ground", "1,200 ft above sea level", "No higher than 400 ft above the ground (or 400 ft over a structure you're within 400 ft of)."],
	["The fastest a drone may go under Part 107?", "100 mph (87 knots) over the ground", "55 mph", "No limit, away from people",
		"87 knots, about 100 mph, over the ground."],
	["How must you keep track of the drone while it flies?", "See it with your own eyes the whole time (glasses are fine)",
		"Through its camera, on the controller's screen", "Only at takeoff and landing",
		"Visual line of sight: you or a visual observer, without binoculars or the camera."],
	["The least visibility you need to fly?", "3 statute miles from where you stand", "1 statute mile", "Whatever you can see",
		"3 statute miles' visibility from the control station."],
	["How far from the clouds must the drone stay?", "500 ft below them and 2,000 ft sideways", "250 ft below, 1,000 ft sideways",
		"Out of them, any distance", "500 ft below a cloud and 2,000 ft horizontally from it."],
	["The fields round Kalona are in Class G airspace. What do you need from air traffic control to fly there?",
		"Nothing: Class G needs no authorization", "An authorization each time", "A flight plan",
		"Class B, C, D and the surface areas of Class E need ATC's authorization (LAANC, say); Class G doesn't."],
	["A job's next to an airport in Class D airspace. Can you spray it?", "Only with ATC's authorization first",
		"Yes, below 400 ft", "Yes, if you call the airport afterwards", "Controlled airspace needs an authorization before you fly in it."],
	["Your drone does $600 of damage to a neighbor's shed. Must you tell the FAA?", "Yes, within 10 days",
		"No, not under $1,000", "Only if someone's hurt",
		"Report a serious injury, or over $500 of damage to anything but the drone, within 10 days."],
	["Drinking before you fly?", "Not within 8 hours, and under 0.04% blood alcohol", "Not within 4 hours",
		"Fine, if you feel all right", "The same as a pilot's: 8 hours bottle to throttle, and under 0.04%."],
	["Flying at night under Part 107?", "Allowed, with lights that can be seen 3 statute miles away",
		"Never allowed", "Allowed over farmland with no lights", "Night flights need anti-collision lights visible for 3 statute miles."],
	["How old must a remote pilot be?", "16", "18", "14", "You must be at least 16 to hold a remote pilot certificate."],
	["To keep flying on your certificate, you must:", "Do the FAA's recurrent training every 24 months",
		"Retake the test every year", "Nothing: it's good for life", "The certificate doesn't run out, but your currency does after 24 calendar months."],
	["Before each flight you must:", "Check the drone's fit to fly (a preflight check)", "Have a mechanic inspect it",
		"File a flight plan", "The remote pilot checks the drone's in a condition for safe operation before each flight."],
	["Part 107 covers drones up to what takeoff weight?", "Under 55 lb", "Under 100 lb", "Any weight",
		"Under 55 lb. A spray drone with a full tank weighs more, so it flies under an exemption (44807) as well."],
	["Spraying pesticide from a drone, for hire, also takes:", "An agricultural aircraft operator certificate (Part 137)",
		"Nothing more than Part 107", "Only the farmer's say-so",
		"Part 137 covers dispensing anything from an aircraft for farming, a drone included (and Iowa wants an applicator's license too)."],
	["What's a NOTAM?", "A Notice to Air Missions: a hazard or a restriction to check before flying", "A drone's registration number",
		"A kind of weather report", "Check the NOTAMs before you fly: a closed airport, a crane, a stadium."],
	["Iowa City's weather report says 18012G18KT. The wind?", "From the south (180°) at 12 knots, gusting to 18",
		"Toward the south at 12 mph", "From 120° at 18 knots", "Direction it's from in degrees, the speed in knots, G for the gusts."],
	["A hot, humid afternoon (a high density altitude) means:", "Less lift: the drone carries less and climbs slower",
		"More lift", "No difference to a drone", "Thin air gives the rotors less to push on."],
	["Spraying past someone who isn't part of the job, from a 70 lb drone?", "No: don't fly over them",
		"Yes, below 50 ft", "Yes, if they wave you on", "A drone that size can't fly over people who aren't taking part."],
	["Who's responsible for the flight?", "The remote pilot in command", "The drone's maker", "The farmer who hired you",
		"The remote pilot in command is directly responsible for it, and the final say."],
	["Where does the drone's FAA registration number go?", "On the outside of the drone", "Inside the battery bay",
		"Nowhere: it's on file", "It has to be on an outside surface, where it can be seen."],
	["A crop duster comes low across the field you're spraying. Who gives way?", "You: land or move clear of it",
		"The plane must avoid you", "Whoever was there first", "A drone gives way to every manned aircraft."],
]


## A test off `seed_`: ASK of QUESTIONS, PASS of them to pass.
static func quiz(seed_: int) -> Bqa:
	return Bqa.quiz(seed_, QUESTIONS, ASK, PASS)


## The day it was passed, in the records at `path` ("": not passed, or no records, as in tests).
static func passed_on(path: String) -> String:
	var cfg := ConfigFile.new()
	if path == "" or cfg.load(path) != OK:
		return ""
	return String(cfg.get_value(DusterRecords.SECTION, KEY, ""))


## Passed on `date`: kept in the records at `path`.
static func record(path: String, date: String) -> void:
	if path == "":
		return
	var cfg := ConfigFile.new()
	cfg.load(path)  # (none yet: a fresh one)
	cfg.set_value(DusterRecords.SECTION, KEY, date)
	cfg.save(path)
