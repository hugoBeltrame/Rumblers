--!strict
-- Fabriqué par tools/build_sounds.py : où se trouve chaque son dans sons/coups.ogg, et son volume (0 à 1).

export type Entry = { Volume: number, Regions: { NumberRange } }

local SoundBank: { [string]: Entry } = {
	Swing = { Volume = 0.35, Regions = { NumberRange.new(0.150, 0.370), NumberRange.new(0.520, 0.740), NumberRange.new(0.890, 1.110) } },
	HeavySwing = { Volume = 0.5, Regions = { NumberRange.new(1.260, 1.620) } },
	KickSwing = { Volume = 0.5, Regions = { NumberRange.new(1.770, 2.070) } },
	SlamDive = { Volume = 0.5, Regions = { NumberRange.new(2.220, 2.670) } },
	Light = { Volume = 0.75, Regions = { NumberRange.new(2.820, 3.140), NumberRange.new(3.290, 3.610), NumberRange.new(3.760, 4.080), NumberRange.new(4.230, 4.550) } },
	Heavy = { Volume = 0.95, Regions = { NumberRange.new(4.700, 5.450), NumberRange.new(5.600, 6.350) } },
	Slam = { Volume = 1.0, Regions = { NumberRange.new(6.500, 8.200) } },
	Blocked = { Volume = 0.6, Regions = { NumberRange.new(8.350, 8.630) } },
	Countered = { Volume = 0.85, Regions = { NumberRange.new(8.780, 9.780) } },
	Dodged = { Volume = 0.45, Regions = { NumberRange.new(9.930, 10.210) } },
	WallStun = { Volume = 0.95, Regions = { NumberRange.new(10.360, 11.460) } },
	KO = { Volume = 1.0, Regions = { NumberRange.new(11.610, 13.210) } },
	Jump = { Volume = 0.25, Regions = { NumberRange.new(13.360, 13.600) } },
	Slide = { Volume = 0.35, Regions = { NumberRange.new(13.750, 14.450) } },
	JumpPad = { Volume = 0.4, Regions = { NumberRange.new(14.600, 15.300) } },
	Zipline = { Volume = 0.35, Regions = { NumberRange.new(15.450, 16.350) } },
	Countdown = { Volume = 0.4, Regions = { NumberRange.new(16.500, 16.720) } },
	RoundStart = { Volume = 0.5, Regions = { NumberRange.new(16.870, 18.770) } },
	Victory = { Volume = 0.6, Regions = { NumberRange.new(18.920, 20.820) } },
	Defeat = { Volume = 0.55, Regions = { NumberRange.new(20.970, 22.670) } },
}

return SoundBank
