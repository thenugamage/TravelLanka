import { MapPin, Mail, Github, Twitter, Linkedin } from 'lucide-react';
import { Link } from 'react-router';

export function Footer() {
  const currentYear = new Date().getFullYear();

  return (
    <footer className="relative bg-[#141115] border-t border-white/10">
      <div className="max-w-7xl mx-auto px-6 py-12">
        <div className="grid md:grid-cols-2 lg:grid-cols-4 gap-12 mb-12">
          {/* Brand */}
          <div className="space-y-4">
            <div className="flex items-center gap-2">
              <div className="w-10 h-10 rounded-xl bg-gradient-to-br from-[#2176FF] to-[#40C9A2] flex items-center justify-center">
                <MapPin className="w-6 h-6 text-white" />
              </div>
              <div>
                <div className="font-bold text-xl">TravelLanka</div>
                <div className="text-xs text-gray-400">Plan Sri Lanka Smarter, with AI</div>
              </div>
            </div>
            <p className="text-sm text-gray-400 leading-relaxed">
              Your AI-powered companion for exploring the beautiful island of Sri Lanka.
              Smart itineraries, real-time updates, and personalized recommendations.
            </p>
          </div>

          {/* Quick Links */}
          <div className="space-y-4">
            <h3 className="font-semibold text-lg">Quick Links</h3>
            <ul className="space-y-2 text-sm text-gray-400">
              <li>
                <a href="#features" className="hover:text-[#2176FF] transition-colors">
                  Features
                </a>
              </li>
              <li>
                <a href="#how-it-works" className="hover:text-[#2176FF] transition-colors">
                  How It Works
                </a>
              </li>
              <li>
                <a href="#download" className="hover:text-[#2176FF] transition-colors">
                  Download
                </a>
              </li>
              <li>
                <a href="#contact" className="hover:text-[#2176FF] transition-colors">
                  Contact
                </a>
              </li>
            </ul>
          </div>

          {/* Resources */}
          <div className="space-y-4">
            <h3 className="font-semibold text-lg">Resources</h3>
            <ul className="space-y-2 text-sm text-gray-400">
              <li>
                <Link to="/privacy" className="hover:text-[#2176FF] transition-colors">
                  Privacy Policy
                </Link>
              </li>
              <li>
                <Link to="/terms" className="hover:text-[#2176FF] transition-colors">
                  Terms of Service
                </Link>
              </li>
              <li>
                <a href="#" className="hover:text-[#2176FF] transition-colors">
                  API Documentation
                </a>
              </li>
              <li>
                <a href="#" className="hover:text-[#2176FF] transition-colors">
                  Support
                </a>
              </li>
            </ul>
          </div>

          {/* Contact */}
          <div className="space-y-4">
            <h3 className="font-semibold text-lg">Get in Touch</h3>
            <div className="space-y-3 text-sm text-gray-400">
              <div className="flex items-center gap-2">
                <Mail className="w-4 h-4 text-[#33A1FD]" />
                <a href="mailto:hello@travellanka.com" className="hover:text-[#2176FF] transition-colors">
                  hello@travellanka.com
                </a>
              </div>
              <div className="pt-2">
                <p className="mb-3">Follow us on social media</p>
                <div className="flex gap-3">
                  <a
                    href="#"
                    className="w-9 h-9 rounded-lg bg-white/5 border border-white/10 hover:border-[#2176FF] hover:bg-[#2176FF]/10 flex items-center justify-center transition-all"
                  >
                    <Twitter className="w-4 h-4" />
                  </a>
                  <a
                    href="#"
                    className="w-9 h-9 rounded-lg bg-white/5 border border-white/10 hover:border-[#2176FF] hover:bg-[#2176FF]/10 flex items-center justify-center transition-all"
                  >
                    <Linkedin className="w-4 h-4" />
                  </a>
                  <a
                    href="#"
                    className="w-9 h-9 rounded-lg bg-white/5 border border-white/10 hover:border-[#2176FF] hover:bg-[#2176FF]/10 flex items-center justify-center transition-all"
                  >
                    <Github className="w-4 h-4" />
                  </a>
                </div>
              </div>
            </div>
          </div>
        </div>

        {/* Bottom Bar */}
        <div className="pt-8 border-t border-white/10 flex flex-col md:flex-row justify-between items-center gap-4 text-sm text-gray-400">
          <div>© {currentYear} TravelLanka. Built with Flutter & FastAPI.</div>
          <div className="flex items-center gap-6">
            <span className="flex items-center gap-2">
              Powered by
              <span className="bg-gradient-to-r from-[#2176FF] to-[#40C9A2] bg-clip-text text-transparent font-semibold">
                Gemini AI
              </span>
            </span>
          </div>
        </div>
      </div>
    </footer>
  );
}
