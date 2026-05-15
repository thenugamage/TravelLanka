import { MessageCircle, Calendar, Map, DollarSign, CloudRain, MapPin } from 'lucide-react';

const features = [
  {
    icon: MessageCircle,
    title: 'AI Chat Planner',
    description: 'Describe your trip in plain English or Sinhala/Tamil. Gemini AI builds a complete itinerary instantly.',
    gradient: 'from-[#2176FF] to-[#33A1FD]',
  },
  {
    icon: Calendar,
    title: 'Smart Itinerary',
    description: 'Hotels, attractions, day-by-day schedules, food tips, weather, and transport — all in one card.',
    gradient: 'from-[#33A1FD] to-[#40C9A2]',
  },
  {
    icon: Map,
    title: 'Interactive Map',
    description: 'Every destination pinned. View your full route with polylines, filter by day, tap for details.',
    gradient: 'from-[#40C9A2] to-[#2176FF]',
  },
  {
    icon: DollarSign,
    title: 'Budget Optimizer',
    description: 'Constraint-based planning keeps you within budget. See cost breakdowns per leg.',
    gradient: 'from-[#2176FF] to-[#40C9A2]',
  },
  {
    icon: CloudRain,
    title: 'Live Weather',
    description: 'Real-time weather for each destination before and during your trip.',
    gradient: 'from-[#33A1FD] to-[#2176FF]',
  },
  {
    icon: MapPin,
    title: 'Nearby Places',
    description: 'Discover hidden gems near your current GPS location.',
    gradient: 'from-[#40C9A2] to-[#33A1FD]',
  },
];

export function Features() {
  return (
    <section className="relative py-24 bg-[#0E1320]">
      {/* Background Decoration */}
      <div className="absolute top-0 left-1/4 w-64 h-64 bg-[#2176FF]/10 rounded-full blur-3xl" />
      <div className="absolute bottom-0 right-1/4 w-64 h-64 bg-[#40C9A2]/10 rounded-full blur-3xl" />

      <div className="relative max-w-7xl mx-auto px-6">
        {/* Section Header */}
        <div className="text-center mb-16 space-y-4">
          <h2 className="text-4xl lg:text-5xl font-bold">
            Everything You Need to{' '}
            <span className="bg-gradient-to-r from-[#2176FF] to-[#40C9A2] bg-clip-text text-transparent">
              Explore Sri Lanka
            </span>
          </h2>
          <p className="text-xl text-gray-400 max-w-2xl mx-auto">
            Powered by AI, designed for travelers who want smart, hassle-free planning
          </p>
        </div>

        {/* Features Grid */}
        <div className="grid md:grid-cols-2 lg:grid-cols-3 gap-6">
          {features.map((feature, index) => (
            <div
              key={index}
              className="group relative p-6 rounded-2xl bg-white/5 backdrop-blur-sm border border-white/10 hover:border-white/20 transition-all duration-300 hover:scale-105"
            >
              {/* Icon with Gradient Background */}
              <div
                className={`inline-flex p-3 rounded-xl bg-gradient-to-br ${feature.gradient} mb-4`}
              >
                <feature.icon className="w-6 h-6 text-white" />
              </div>

              {/* Content */}
              <h3 className="text-xl font-semibold mb-2">{feature.title}</h3>
              <p className="text-gray-400 leading-relaxed">{feature.description}</p>

              {/* Hover Glow Effect */}
              <div
                className={`absolute inset-0 rounded-2xl bg-gradient-to-br ${feature.gradient} opacity-0 group-hover:opacity-10 blur-xl transition-opacity duration-300 -z-10`}
              />
            </div>
          ))}
        </div>
      </div>
    </section>
  );
}
