--!strict
-- A page is plain text or { heading, text }.
local Story = {}

Story.scenes = {
	[1] = {
		"HAMBURG  /  OCTOBER 16, 1987",
		"My name's Paul. I weld ships. This morning my daughter Leni interviewed me with a spoon for a microphone. \"What time will you be home tonight?\" I said I'd make it back for dinner.",
		"I didn't. When I came home, Leni and my wife Eva were gone for good. The only thing left was a tape in the machine. Eva had recorded the men who did it.",
		"I pressed play. The room filled with static. Then I smelled the harbor, and I was standing in it. Tonight, again. This time I know who's coming.",
	},
	[5] = {
		"Every man on this tape is a recording. Hit them and they fall apart into noise. I keep telling myself that.",
		"Uwe is different. We shared a pot of coffee every morning. He opened the gate for them.",
	},
	[8] = {
		"I rewound to this morning. Just to hear it. \"What time will you be home tonight?\"",
		"The tape gets thinner every time I do that.",
	},
	[10] = {
		"Bruno had our key. I gave it to him years ago, in case Leni ever came home to a locked door.",
		"There's nothing after him on this side of the tape. I checked. I've been here before.",
	},
} :: { [number]: { string } }

Story.boss = {
	[5] = { "\"I have a boy, Paul. He's Leni's age.\" Uwe was on his knees in the static.", "\"Go home to him,\" I said. He didn't ask what I would go home to.", "I left him tied to his own gate for the police. I heard the boy's name all the way to the slipway." },
	[6] = { "\"She offered me coffee,\" Bruno said. \"Your Eva. She thought I'd come to fix the sink.\"", "I left him the key. He'd have to look at it every day. So would I.", "I heard the sirens come for him. I'd thought it would feel like something." },
} :: { [number]: { string } }

function Story.ending(spared: number): { string }
	local last = if spared == 2
		then "I let them both go home. Leni would have asked why I looked so sad about it."
		elseif spared == 1 then "One of them went home tonight. I couldn't tell anyone why it was him and not the other."
		else "They'd both answer for it. Nobody was left to shout at. I set the table for three. It was the only thing my hands remembered."
	return {
		last,
		"The tape ran out. The machine clicked. I was back in the kitchen, and it was still quiet.",
		"You can rewind a night as often as you want. It always ends in the same place.",
		"But there was a second side. In Leni's handwriting it said: FOR PAPA.",
		"END OF SIDE A",
	}
end

Story.quotes = {
	"Nobody tells you an empty chair can be louder than a gunshot.",
	"I used to count the hours. Now I count the things we did for the last time.",
	"I wanted to turn the clock back. Every step took me farther away from them.",
	"Home was there as long as someone waited for me.",
	"I could weld any seam on a ship. This one kept splitting open.",
	"A tape remembers everything except how to go on.",
	"The city woke to a new day. I was still trapped in yesterday.",
}

Story.barks = {
	spot = { "There! By the crates!", "It's Paul!", "You shouldn't be here!", "Eyes on him!", "Didn't we do this already?" },
	lost = { "Where'd he go?", "Lost him. Spread out.", "He was right here..." },
	curious = { "Did you hear that?", "Somebody there?", "I've had this dream before." },
	hurt = { "My arm!", "I'm hit!", "He got me!", "What's happening to my hands?" },
	plead = { "Please, I've got a family!", "I just work the night shift!", "I never touched them!", "Not again, not again..." },
	join = { "Okay. Okay! I'm with you.", "I never liked these guys.", "Just get me home after this." },
	echo = { "There's two of him!", "What is that thing?", "He's in two places!" },
}
return Story
