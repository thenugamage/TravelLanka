import { Download, ChevronDown } from 'lucide-react';

export function Hero() {
  return (
    <section className="relative min-h-screen flex items-center justify-center overflow-hidden">
      {/* Background Image with Overlay */}
      <div className="absolute inset-0 z-0">
        <img
          src="https://images.unsplash.com/photo-1552055568-f8c4fb8c6320?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&ixid=M3w3Nzg4Nzd8MHwxfHNlYXJjaHwzfHxTcmklMjBMYW5rYSUyMGFlcmlhbCUyMGxhbmRzY2FwZSUyMGJlYWNoJTIwdGVtcGxlfGVufDF8fHx8MTc3ODI2MDc1OHww&ixlib=rb-4.1.0&q=80&w=1080"
          alt="Sri Lanka Aerial View"
          className="w-full h-full object-cover"
        />
        <div className="absolute inset-0 bg-gradient-to-b from-[#0E1320]/90 via-[#0E1320]/80 to-[#0E1320]/95" />
      </div>

      {/* Animated gradient blobs */}
      <div className="absolute top-1/4 -left-48 w-96 h-96 bg-[#2176FF]/20 rounded-full blur-3xl animate-pulse" />
      <div className="absolute bottom-1/4 -right-48 w-96 h-96 bg-[#33A1FD]/20 rounded-full blur-3xl animate-pulse delay-1000" />

      {/* Content */}
      <div className="relative z-10 max-w-7xl mx-auto px-6 py-20 grid lg:grid-cols-2 gap-12 items-center">
        {/* Left: Text Content */}
        <div className="space-y-8">
          <div className="inline-block px-4 py-2 rounded-full bg-[#2176FF]/10 border border-[#2176FF]/30 backdrop-blur-sm">
            <span className="bg-gradient-to-r from-[#2176FF] to-[#33A1FD] bg-clip-text text-transparent">
              AI-Powered Travel Planning
            </span>
          </div>

          <h1 className="text-5xl lg:text-7xl font-bold leading-tight">
            Your AI Travel Planner for{' '}
            <span className="bg-gradient-to-r from-[#2176FF] via-[#33A1FD] to-[#40C9A2] bg-clip-text text-transparent">
              Sri Lanka
            </span>
          </h1>

          <p className="text-xl text-gray-300 leading-relaxed">
            Chat naturally, get a full itinerary — hotels, transport, attractions, budget — in seconds.
          </p>

          {/* CTAs */}
          <div className="flex flex-wrap gap-4 items-center">
            <button className="px-8 py-4 rounded-xl bg-[#40C9A2] text-[#0E1320] hover:bg-[#40C9A2]/90 transition-all shadow-lg shadow-[#40C9A2]/25 flex items-center gap-2">
              <Download className="w-5 h-5" />
              Download on Android
            </button>

            <button className="px-8 py-4 rounded-xl border border-white/20 backdrop-blur-sm hover:bg-white/5 transition-all flex items-center gap-2">
              Learn More
              <ChevronDown className="w-5 h-5" />
            </button>
          </div>

          {/* Quick Stats */}
          <div className="flex gap-8 pt-4">
            <div>
              <div className="text-3xl font-bold text-[#40C9A2]">44+</div>
              <div className="text-sm text-gray-400">Destinations</div>
            </div>
            <div>
              <div className="text-3xl font-bold text-[#33A1FD]">254</div>
              <div className="text-sm text-gray-400">Routes</div>
            </div>
            <div>
              <div className="text-3xl font-bold text-[#2176FF]">9</div>
              <div className="text-sm text-gray-400">Provinces</div>
            </div>
          </div>
        </div>

        {/* Right: Phone Mockup */}
        <div className="flex justify-center lg:justify-end">
          <div className="relative">
            {/* Glow effect */}
            <div className="absolute inset-0 bg-gradient-to-tr from-[#2176FF]/30 to-[#40C9A2]/30 blur-3xl" />

            {/* Phone Frame */}
            <div className="relative w-[300px] h-[600px] rounded-[40px] bg-black border-8 border-gray-800 shadow-2xl overflow-hidden">
              {/* Screen Content - Placeholder */}
              <div className="w-full h-full bg-gradient-to-br from-[#1A2035] to-[#0E1320] p-6 overflow-hidden">
                {/* Status Bar */}
                <div className="flex justify-between items-center mb-6">
                  <div className="text-xs text-gray-400">9:41</div>
                  <div className="flex gap-1">
                    <div className="w-4 h-4 bg-white/20 rounded-sm" />
                    <div className="w-4 h-4 bg-white/20 rounded-sm" />
                  </div>
                </div>

                {/* App Header */}
                <div className="mb-6">
                  <h2 className="text-xl font-bold">TravelLanka</h2>
                  <p className="text-xs text-gray-400">Plan Sri Lanka Smarter</p>
                </div>

                {/* Chat Bubbles */}
                <div className="space-y-4">
                  <div className="bg-white/5 backdrop-blur-sm border border-white/10 rounded-2xl p-3 ml-auto max-w-[80%]">
                    <p className="text-sm">Plan a 5-day trip to Ella and Sigiriya</p>
                  </div>

                  <div className="bg-gradient-to-r from-[#2176FF]/20 to-[#33A1FD]/20 backdrop-blur-sm border border-[#2176FF]/30 rounded-2xl p-3 max-w-[90%]">
                    <p className="text-sm">I've created a 5-day itinerary for you! ✨</p>
                  </div>

                  {/* Itinerary Card Preview */}
                  <div className="bg-white/5 backdrop-blur-sm border border-white/10 rounded-xl p-3 space-y-2">
                    <div className="w-full h-24 bg-gradient-to-br from-[#2176FF]/20 to-[#40C9A2]/20 rounded-lg" />
                    <div className="text-xs font-semibold">Day 1: Colombo to Ella</div>
                    <div className="flex gap-2">
                      <div className="px-2 py-1 bg-[#40C9A2]/20 rounded text-xs">Train</div>
                      <div className="px-2 py-1 bg-[#2176FF]/20 rounded text-xs">Hotel</div>
                    </div>
                  </div>
                </div>
              </div>

              {/* Home Indicator */}
              <div className="absolute bottom-2 left-1/2 -translate-x-1/2 w-32 h-1 bg-white/30 rounded-full" />
            </div>
          </div>
        </div>
      </div>

      {/* Scroll Indicator */}
      <div className="absolute bottom-8 left-1/2 -translate-x-1/2 animate-bounce">
        <ChevronDown className="w-8 h-8 text-white/50" />
      </div>
    </section>
  );
}
