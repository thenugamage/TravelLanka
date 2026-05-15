import { MapPin, Route, Map, Sparkles } from 'lucide-react';

const stats = [
  {
    icon: MapPin,
    value: '44+',
    label: 'Destinations',
    color: '#2176FF',
  },
  {
    icon: Route,
    value: '254',
    label: 'Transport Routes',
    color: '#33A1FD',
  },
  {
    icon: Map,
    value: '9',
    label: 'Provinces Covered',
    color: '#40C9A2',
  },
  {
    icon: Sparkles,
    value: 'AI',
    label: 'Powered Planning',
    color: '#2176FF',
  },
];

export function Stats() {
  return (
    <section className="relative py-16 bg-gradient-to-r from-[#1A2035] via-[#0E1320] to-[#1A2035]">
      {/* Background Pattern */}
      <div className="absolute inset-0 opacity-5">
        <svg width="100%" height="100%">
          <pattern id="grid" width="40" height="40" patternUnits="userSpaceOnUse">
            <path d="M 40 0 L 0 0 0 40" fill="none" stroke="white" strokeWidth="1" />
          </pattern>
          <rect width="100%" height="100%" fill="url(#grid)" />
        </svg>
      </div>

      <div className="relative max-w-7xl mx-auto px-6">
        <div className="grid grid-cols-2 lg:grid-cols-4 gap-8 lg:gap-12">
          {stats.map((stat, index) => (
            <div key={index} className="text-center space-y-3">
              {/* Icon */}
              <div className="flex justify-center">
                <div
                  className="inline-flex p-3 rounded-xl"
                  style={{ backgroundColor: `${stat.color}20` }}
                >
                  <stat.icon className="w-8 h-8" style={{ color: stat.color }} />
                </div>
              </div>

              {/* Value */}
              <div
                className="text-4xl lg:text-5xl font-bold"
                style={{ color: stat.color }}
              >
                {stat.value}
              </div>

              {/* Label */}
              <div className="text-sm lg:text-base text-gray-400">{stat.label}</div>
            </div>
          ))}
        </div>
      </div>
    </section>
  );
}
