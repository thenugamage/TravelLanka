import { Download, Smartphone } from 'lucide-react';

export function DownloadCTA() {
  return (
    <section className="relative py-24 bg-[#0E1320] overflow-hidden">
      {/* Background Decorations */}
      <div className="absolute inset-0">
        {/* Gradient blobs */}
        <div className="absolute top-0 left-1/4 w-96 h-96 bg-[#2176FF]/20 rounded-full blur-3xl animate-pulse" />
        <div className="absolute bottom-0 right-1/4 w-96 h-96 bg-[#40C9A2]/20 rounded-full blur-3xl animate-pulse delay-1000" />

        {/* Sri Lanka map watermark */}
        <div className="absolute inset-0 opacity-5 flex items-center justify-center">
          <svg width="400" height="600" viewBox="0 0 200 300" fill="none">
            <path
              d="M 100 50 Q 120 70, 130 100 L 140 150 Q 145 180, 135 210 Q 120 240, 90 245 Q 60 240, 50 210 Q 40 180, 45 150 L 55 100 Q 65 70, 80 50 Q 90 40, 100 50 Z"
              stroke="white"
              strokeWidth="2"
              fill="none"
            />
          </svg>
        </div>
      </div>

      <div className="relative max-w-5xl mx-auto px-6 text-center space-y-10">
        {/* Icon */}
        <div className="flex justify-center">
          <div className="inline-flex p-4 rounded-2xl bg-gradient-to-br from-[#2176FF]/20 to-[#40C9A2]/20 border border-white/10 backdrop-blur-sm">
            <Smartphone className="w-12 h-12 text-[#33A1FD]" />
          </div>
        </div>

        {/* Heading */}
        <div className="space-y-4">
          <h2 className="text-4xl lg:text-6xl font-bold">
            Start Planning Your{' '}
            <span className="bg-gradient-to-r from-[#2176FF] via-[#33A1FD] to-[#40C9A2] bg-clip-text text-transparent">
              Sri Lanka Trip
            </span>{' '}
            Today
          </h2>
          <p className="text-xl text-gray-400 max-w-2xl mx-auto">
            Free to use. No account required to explore.
          </p>
        </div>

        {/* Download Buttons */}
        <div className="flex flex-col sm:flex-row gap-4 justify-center items-center pt-6">
          {/* Download APK Button */}
          <button className="group relative px-8 py-4 rounded-xl bg-[#40C9A2] text-[#0E1320] hover:bg-[#40C9A2]/90 transition-all shadow-2xl shadow-[#40C9A2]/30 flex items-center gap-3 min-w-[240px] justify-center">
            <Download className="w-6 h-6" />
            <div className="text-left">
              <div className="text-xs opacity-80">Download</div>
              <div className="text-lg font-semibold">TravelLanka APK</div>
            </div>

            {/* Hover glow */}
            <div className="absolute inset-0 rounded-xl bg-[#40C9A2] opacity-0 group-hover:opacity-20 blur-xl transition-opacity" />
          </button>

          {/* Google Play Badge */}
          <button className="group relative px-8 py-4 rounded-xl bg-white/5 backdrop-blur-sm border border-white/20 hover:border-white/30 transition-all flex items-center gap-3 min-w-[240px] justify-center">
            <svg className="w-6 h-6" viewBox="0 0 24 24" fill="none">
              <path
                d="M3 20.5V3.5C3 2.91 3.34 2.39 3.84 2.15L13.69 12L3.84 21.85C3.34 21.6 3 21.09 3 20.5Z"
                fill="#00D9FF"
              />
              <path
                d="M16.81 15.12L6.05 21.34L14.54 12.85L16.81 15.12Z"
                fill="#00D9FF"
              />
              <path
                d="M20.16 10.81C20.5 11.08 20.75 11.5 20.75 12C20.75 12.5 20.5 12.92 20.16 13.19L17.89 14.5L15.39 12L17.89 9.5L20.16 10.81Z"
                fill="#00D9FF"
              />
              <path d="M6.05 2.66L16.81 8.88L14.54 11.15L6.05 2.66Z" fill="#00D9FF" />
            </svg>
            <div className="text-left">
              <div className="text-xs text-gray-400">Get it on</div>
              <div className="text-lg font-semibold">Google Play</div>
            </div>
          </button>
        </div>

        {/* Additional Info */}
        <div className="pt-8 space-y-2">
          <div className="flex items-center justify-center gap-6 text-sm text-gray-400">
            <div className="flex items-center gap-2">
              <div className="w-2 h-2 bg-[#40C9A2] rounded-full" />
              Free to Download
            </div>
            <div className="flex items-center gap-2">
              <div className="w-2 h-2 bg-[#33A1FD] rounded-full" />
              No Subscription
            </div>
            <div className="flex items-center gap-2">
              <div className="w-2 h-2 bg-[#2176FF] rounded-full" />
              Offline Capable
            </div>
          </div>
        </div>
      </div>
    </section>
  );
}
