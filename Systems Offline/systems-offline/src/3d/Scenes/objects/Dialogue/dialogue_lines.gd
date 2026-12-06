extends Node

class_name  DialogueLines

const First_Dialogue_Audio: AudioStream = preload("res://src/3d/Sound/Dialogue/Fixing comms dialogue v1.mp3")

const First_Dialogue := [
	["Finally, it works!", "???", 2.5],
	["Chiati, shut it!", "???", 3.6],
	["Greetings, human. My name is Amero.", "???", 3.7],
	["I am speaking to you through our one-way communication system. I'm pleased to see that you've managed to restore it.", "AMERO", 7.5],
	["Your technical abilities may prove quite useful.", "AMERO", 3.8],
	["Hopefully...", "CHIATI?", 1.4],
	["Chiati!", "AMERO", 1.5],
	["Well, the voice you just heard belongs to my sibling, Chiati.", "AMERO", 4.0],
	["You can ignore them. ", "AMERO", 1.2],
	["We come from the planet Espronia, and as you can probably see, we've encountered a slight complication during our travels.", "AMERO", 7.8],
	["Because somebody said they were an excellent pilot.", "CHIATI", 3.5],
	["I said I had studied piloting.", "AMERO", 3.2],
	["You said you were a prodigy!", "CHIATI", 1.4],
	["As a result of said complication, the emergency lockdown has been activated.", "AMERO", 4.9],
	["So you're stuck aboard our ship, and we're stuck in our flight pods on this stupid planet.", "CHIATI", 6.0],
	["Yes, the emergency lockdown prevents us from getting out of our pods, we can't reach the controls ourselves.", "AMERO", 6.3],
	["So we need you, I guess…", "CHIATI", 2.3],
	["You can do the repairs, make your way to the cockpit, and deactivate the lockdown.", "AMERO", 6.0],
	["Once the ship is operational again, we can return you home safely.", "AMERO", 5.0],
	["Oh and start writing down everything that's so great about your planet! Then you can tell us all about it when you get here.", "CHIATI", 7.0],
	["Chiati, perhaps we should allow our guest to concentrate on the repairs first.", "AMERO", 5.0],
	["I'm just curious!", "CHIATI", 2.0],
	["Please make your way to the engine. It is up the elevator and through the laboratory. 
	When you are there, we'll guide you through the necessary repairs as best we can.", "AMERO", 10.0],
]


const Entering_Lab_Audio: AudioStream = preload("res://src/3d/Sound/Dialogue/Intercom start.wav")

const Entering_Lab := [
	["Excellent. Now make your way to the engine, you should find the door on your right.", "AMERO", 5.0],
	["Wait! Before you go, could you check on Bean for me? He’s the little blue bird in the center of the room.", "CHIATI", 6.5],
	["Chiati we don’t have time for this.", "AMERO", 2.0],
	["Why not? I just want to make sure he’s okay", "CHIATI", 3.0],
	["Human, please ignore my sibling and simply head for the engine room.", "AMERO", 3.5],
]


const Locked_Engine_Audio: AudioStream = preload("res://src/3d/Sound/Dialogue/Intercom start.wav")

const Locked_Engine := [
	["Ah- hold on, is the door blocked?", "AMERO", 2.0],
	["Ha! Did the great ‘Captain’ Amero not foresee this pradica-", "CHIATI", 5.0],
	["pri-", "CHIATI", 1.0],
	["preda-", "CHIATI", 1.0],
	["", "CHIATI", 1.5],
	["…problem?", "CHIATI", 2.0],
	["O- Of course I did! It’s merely a test for you, human. 
	Someone as clever as you should have no problem finding another way in.", "AMERO", 7.0],
]


const Collecting_Gravity_Audio: AudioStream = preload("res://src/3d/Sound/Dialogue/Intercom start.wav")

const Collecting_Gravity := [
	["Ooo~ did you just pick up another part of the multitool? What does it do?", "CHIATI", 4.0],
	["Obviously we know what it does. We are merely asking you to demonstrate so we can properly assess your understanding of the multitool.", "AMERO", 7.0],
]


const Using_Gravity_Audio: AudioStream = preload("res://src/3d/Sound/Dialogue/Intercom start.wav")

const Using_Gravity := [
	["Wow! THAT’S how you get up there?!", "CHIATI", 2.0],
	["Chiati!!", "AMERO", 1.5],
	["Uhh, I mean- Well done, human.", "CHIATI", 2.0],
]


const Entering_Engine_Audio: AudioStream = preload("res://src/3d/Sound/Dialogue/Intercom start.wav")

const Entering_Engine := [
	["Now that you are here-", "AMERO", 1.5],
	["Finally…", "CHIATI", 1.5],
	["-we can start the repairs.", "AMERO", 2.0],
	["", "AMERO", 1.5],
	["Let’s see…", "AMERO", 1.5],
	["", "AMERO", 2.0],
	["You can-", "AMERO", 1.5],
	["What if-", "AMERO", 1.5],
	["Hmm…", "AMERO", 2.0],
	["There’s-", "AMERO", 1.5],
	["Well you know what human, you’ve done a tremendous job with repairs so far, why don’t you continue to show us exactly what you’re capable of?", "AMERO", 8.0],
	["Yeah, like-", "CHIATI", 1.5],
	["[CONNECTION TERMINATED]", "SYSTEM", 2.0],
]


const Fixing_Engine_Audio: AudioStream = preload("res://src/3d/Sound/Dialogue/Intercom start.wav")

const Fixing_Engine := [
	["Wonderf-", "AMERO", 1.5],
	["Hey you cut me off last time!!", "CHIATI", 2.0],
	["I highly doubt you had anything of value to add, Chiati.", "AMERO", 3.5],
	["I have value!", "CHIATI", 2.0],
	["", "AMERO", 3.0],
	["As I was saying, wonderfully done human!", "AMERO", 2.0],
	["Our vessel’s full power has been restored now, and we will bring you home. However, we appear to still be stuck in our flight pods.", "AMERO", 7.5],
	["Good, leave Amero here and get me out. You can find my pod if you go through the door in the telescope room, past the hallway.", "CHIATI", 8.0],
	["Telescope… room? Chiati, surely-", "AMERO", 3.0],
	["[CONNECTION TERMINATED]", "SYSTEM", 2.0],
]
