export function AppScreens() {
  const screens = [
    {
      title: 'AI Chat',
      description: 'Natural conversation with AI planner',
      mockup: (
        <div className="w-full h-full bg-gradient-to-br from-[#1A2035] to-[#0E1320] p-4 flex flex-col">
          <div className="flex-1 space-y-3 overflow-hidden">
            <div className="bg-white/5 backdrop-blur-sm border border-white/10 rounded-2xl p-3 ml-auto max-w-[75%]">
              <p className="text-xs">I want to visit Sigiriya and relax on a beach</p>
            </div>
            <div className="bg-gradient-to-r from-[#2176FF]/20 to-[#33A1FD]/20 backdrop-blur-sm border border-[#2176FF]/30 rounded-2xl p-3 max-w-[85%]">
              <p className="text-xs">Perfect! How many days do you have?</p>
            </div>
            <div className="bg-white/5 backdrop-blur-sm border border-white/10 rounded-2xl p-3 ml-auto max-w-[60%]">
              <p className="text-xs">5 days, $800 budget</p>
            </div>
            <div className="bg-gradient-to-r from-[#2176FF]/20 to-[#33A1FD]/20 backdrop-blur-sm border border-[#2176FF]/30 rounded-2xl p-3 max-w-[90%]">
              <p className="text-xs">Creating your itinerary... ✨</p>
            </div>
          </div>
        </div>
      ),
    },
    {
      title: 'Itinerary Card',
      description: 'Detailed day-by-day planning',
      mockup: (
        <div className="w-full h-full bg-gradient-to-br from-[#1A2035] to-[#0E1320] p-4 flex flex-col gap-3 overflow-hidden">
          <div className="bg-white/5 backdrop-blur-sm border border-white/10 rounded-xl p-3 space-y-2">
            <div className="w-full h-20 bg-gradient-to-br from-[#2176FF]/30 to-[#40C9A2]/30 rounded-lg flex items-center justify-center">
              <div className="text-xs text-gray-400">Sigiriya Rock</div>
            </div>
            <div className="text-xs font-semibold">Day 2: Sigiriya</div>
            <div className="flex gap-2 flex-wrap">
              <div className="px-2 py-1 bg-[#2176FF]/20 rounded text-xs">Heritage</div>
              <div className="px-2 py-1 bg-[#40C9A2]/20 rounded text-xs">$45</div>
            </div>
          </div>
          <div className="bg-white/5 backdrop-blur-sm border border-white/10 rounded-xl p-3 space-y-2">
            <div className="text-xs font-semibold">Transport Options</div>
            <div className="space-y-2">
              <div className="flex justify-between items-center text-xs">
                <span>🚗 Car</span>
                <span className="text-[#40C9A2]">$35</span>
              </div>
              <div className="flex justify-between items-center text-xs">
                <span>🚌 Bus</span>
                <span className="text-[#40C9A2]">$8</span>
              </div>
            </div>
          </div>
        </div>
      ),
    },
    {
      title: 'Interactive Map',
      description: 'Visualize your route',
      mockup: (
        <div className="w-full h-full bg-gradient-to-br from-[#1A2035] to-[#0E1320] p-4 relative overflow-hidden">
          {/* Map Background */}
          <div className="absolute inset-4 bg-[#0E1320] rounded-xl overflow-hidden">
            {/* Simplified map representation */}
            <div className="w-full h-full relative">
              {/* Grid pattern */}
              <div className="absolute inset-0 opacity-10">
                {[...Array(8)].map((_, i) => (
                  <div key={i} className="h-[12.5%] border-b border-white/20" />
                ))}
              </div>

              {/* Route line */}
              <svg className="absolute inset-0 w-full h-full">
                <path
                  d="M 30 100 Q 80 80, 120 120 T 200 140"
                  stroke="#33A1FD"
                  strokeWidth="2"
                  fill="none"
                  strokeDasharray="5,5"
                />
              </svg>

              {/* Location pins */}
              <div className="absolute top-[30%] left-[15%] w-6 h-6 bg-[#2176FF] rounded-full border-2 border-white flex items-center justify-center text-xs">
                1
              </div>
              <div className="absolute top-[45%] left-[45%] w-6 h-6 bg-[#33A1FD] rounded-full border-2 border-white flex items-center justify-center text-xs">
                2
              </div>
              <div className="absolute top-[55%] left-[75%] w-6 h-6 bg-[#40C9A2] rounded-full border-2 border-white flex items-center justify-center text-xs">
                3
              </div>
            </div>
          </div>

          {/* Floating info card */}
          <div className="absolute bottom-6 left-6 right-6 bg-white/10 backdrop-blur-sm border border-white/20 rounded-xl p-2">
            <div className="text-xs font-semibold">Colombo → Sigiriya</div>
            <div className="text-xs text-gray-400">165 km • 4.5 hours</div>
          </div>
        </div>
      ),
    },
    {
      title: 'Explore',
      description: 'Discover destinations',
      mockup: (
        <div className="w-full h-full bg-gradient-to-br from-[#1A2035] to-[#0E1320] p-4 grid grid-cols-2 gap-2 overflow-hidden">
          {[
            { name: 'Sigiriya', tag: 'Heritage' },
            { name: 'Mirissa', tag: 'Beach' },
            { name: 'Ella', tag: 'Nature' },
            { name: 'Kandy', tag: 'Culture' },
          ].map((dest, i) => (
            <div
              key={i}
              className="bg-white/5 backdrop-blur-sm border border-white/10 rounded-xl p-2 space-y-1"
            >
              <div className="w-full h-16 bg-gradient-to-br from-[#2176FF]/20 to-[#40C9A2]/20 rounded-lg" />
              <div className="text-xs font-semibold">{dest.name}</div>
              <div className="px-2 py-0.5 bg-[#33A1FD]/20 rounded text-xs inline-block">
                {dest.tag}
              </div>
            </div>
          ))}
        </div>
      ),
    },
  ];

  return (
    <section className="relative py-24 bg-[#0E1320]">
      <div className="max-w-7xl mx-auto px-6">
        {/* Section Header */}
        <div className="text-center mb-16 space-y-4">
          <h2 className="text-4xl lg:text-5xl font-bold">See It In Action</h2>
          <p className="text-xl text-gray-400 max-w-2xl mx-auto">
            A glimpse into the TravelLanka app experience
          </p>
        </div>

        {/* Screens Grid */}
        <div className="grid md:grid-cols-2 lg:grid-cols-4 gap-8">
          {screens.map((screen, index) => (
            <div key={index} className="flex flex-col items-center space-y-4">
              {/* Phone Frame */}
              <div className="relative group">
                {/* Glow effect */}
                <div className="absolute inset-0 bg-gradient-to-tr from-[#2176FF]/20 to-[#40C9A2]/20 blur-2xl group-hover:blur-3xl transition-all" />

                {/* Phone */}
                <div className="relative w-[220px] h-[440px] rounded-[32px] bg-black border-[6px] border-gray-800 shadow-2xl overflow-hidden">
                  {/* Screen */}
                  <div className="w-full h-full overflow-hidden">{screen.mockup}</div>

                  {/* Home Indicator */}
                  <div className="absolute bottom-1 left-1/2 -translate-x-1/2 w-20 h-1 bg-white/30 rounded-full" />
                </div>
              </div>

              {/* Label */}
              <div className="text-center">
                <h3 className="text-lg font-semibold">{screen.title}</h3>
                <p className="text-sm text-gray-400">{screen.description}</p>
              </div>
            </div>
          ))}
        </div>
      </div>
    </section>
  );
}
