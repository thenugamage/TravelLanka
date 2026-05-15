import { MessageSquare, FileText, Compass } from 'lucide-react';

const steps = [
  {
    number: 1,
    icon: MessageSquare,
    title: 'Tell the AI your plan',
    description: 'Chat naturally about where you want to go, how long you have, and your preferences',
    color: '#2176FF',
  },
  {
    number: 2,
    icon: FileText,
    title: 'Get a full itinerary',
    description: 'Receive a complete day-by-day plan with hotels, transport options, attractions, and budget',
    color: '#33A1FD',
  },
  {
    number: 3,
    icon: Compass,
    title: 'Explore Sri Lanka',
    description: 'Use the interactive map, weather updates, and nearby places to make the most of your trip',
    color: '#40C9A2',
  },
];

export function HowItWorks() {
  return (
    <section className="relative py-24 bg-[#141115]">
      <div className="max-w-7xl mx-auto px-6">
        {/* Section Header */}
        <div className="text-center mb-20 space-y-4">
          <h2 className="text-4xl lg:text-5xl font-bold">How It Works</h2>
          <p className="text-xl text-gray-400 max-w-2xl mx-auto">
            Three simple steps to your perfect Sri Lanka adventure
          </p>
        </div>

        {/* Steps */}
        <div className="relative">
          {/* Connecting Line */}
          <div className="hidden lg:block absolute top-1/2 left-0 right-0 h-1 bg-gradient-to-r from-[#2176FF] via-[#33A1FD] to-[#40C9A2] -translate-y-1/2 opacity-20" />

          <div className="grid lg:grid-cols-3 gap-12 lg:gap-8 relative">
            {steps.map((step, index) => (
              <div key={index} className="flex flex-col items-center text-center space-y-6">
                {/* Icon Circle */}
                <div className="relative">
                  {/* Glow Effect */}
                  <div
                    className="absolute inset-0 rounded-full blur-2xl opacity-30"
                    style={{ backgroundColor: step.color }}
                  />

                  {/* Icon Container */}
                  <div
                    className="relative w-24 h-24 rounded-full flex items-center justify-center border-4"
                    style={{
                      borderColor: step.color,
                      backgroundColor: 'rgba(255, 255, 255, 0.05)',
                    }}
                  >
                    <step.icon className="w-10 h-10" style={{ color: step.color }} />
                  </div>

                  {/* Step Number Badge */}
                  <div
                    className="absolute -top-2 -right-2 w-8 h-8 rounded-full flex items-center justify-center text-sm font-bold text-white"
                    style={{ backgroundColor: step.color }}
                  >
                    {step.number}
                  </div>
                </div>

                {/* Content */}
                <div className="space-y-3">
                  <h3 className="text-2xl font-semibold">{step.title}</h3>
                  <p className="text-gray-400 leading-relaxed max-w-sm mx-auto">
                    {step.description}
                  </p>
                </div>
              </div>
            ))}
          </div>
        </div>

        {/* Bottom CTA */}
        <div className="text-center mt-20">
          <button className="px-8 py-4 rounded-xl bg-gradient-to-r from-[#2176FF] to-[#33A1FD] text-white hover:opacity-90 transition-all shadow-lg shadow-[#2176FF]/25">
            Get Started Now
          </button>
        </div>
      </div>
    </section>
  );
}
