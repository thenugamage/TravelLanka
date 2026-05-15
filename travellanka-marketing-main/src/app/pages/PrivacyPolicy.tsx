import { ArrowLeft } from 'lucide-react';
import { Link } from 'react-router';

export function PrivacyPolicy() {
  return (
    <div className="min-h-screen bg-[#0E1320] text-white py-20">
      <div className="max-w-4xl mx-auto px-6">
        {/* Back Button */}
        <Link
          to="/"
          className="inline-flex items-center gap-2 text-[#33A1FD] hover:text-[#2176FF] transition-colors mb-8"
        >
          <ArrowLeft className="w-5 h-5" />
          Back to Home
        </Link>

        {/* Header */}
        <div className="mb-12">
          <h1 className="text-4xl lg:text-5xl font-bold mb-4">Privacy Policy</h1>
          <p className="text-gray-400">Effective Date: May 8, 2026</p>
          <p className="text-gray-400">App Name: TravelLanka</p>
          <p className="text-gray-400">Contact: thenugamage123@gmail.com</p>
        </div>

        {/* Content */}
        <div className="prose prose-invert max-w-none space-y-8">
          <section className="space-y-4">
            <h2 className="text-2xl font-semibold text-[#2176FF]">1. Information We Collect</h2>

            <div>
              <h3 className="text-xl font-semibold mb-2">Account Information</h3>
              <p className="text-gray-300 leading-relaxed">
                When you register, we collect your full name and email address. Passwords are stored as a
                one-way cryptographic hash — we never store your plain-text password. If you sign in with
                Google, we receive your name and email from Google OAuth and do not store a password.
              </p>
            </div>

            <div>
              <h3 className="text-xl font-semibold mb-2">Trip & Itinerary Data</h3>
              <p className="text-gray-300 leading-relaxed">
                Itineraries you generate or save are stored in our database linked to your account. This
                includes destinations, hotels, dates, budget, and day plans.
              </p>
            </div>

            <div>
              <h3 className="text-xl font-semibold mb-2">AI Chat History</h3>
              <p className="text-gray-300 leading-relaxed">
                Messages you send to the AI planner are processed by Google Gemini to generate responses.
                We do not permanently store your raw chat messages beyond the active session.
              </p>
            </div>

            <div>
              <h3 className="text-xl font-semibold mb-2">Location Data</h3>
              <p className="text-gray-300 leading-relaxed">
                The app requests your device's GPS location only when you use the Nearby Places or Map
                features. Location is used in real time and is not stored on our servers.
              </p>
            </div>

            <div>
              <h3 className="text-xl font-semibold mb-2">Device & Usage Data</h3>
              <p className="text-gray-300 leading-relaxed">
                We do not collect analytics, crash reports, or advertising identifiers.
              </p>
            </div>
          </section>

          <section className="space-y-4">
            <h2 className="text-2xl font-semibold text-[#2176FF]">2. How We Use Your Information</h2>
            <ul className="list-disc list-inside space-y-2 text-gray-300">
              <li>To create and manage your account</li>
              <li>To generate, save, and retrieve your travel itineraries</li>
              <li>To provide AI-powered trip planning via Google Gemini</li>
              <li>To show nearby places and map routes based on your location</li>
              <li>To send email verification on registration</li>
              <li>To respond to support requests</li>
            </ul>
          </section>

          <section className="space-y-4">
            <h2 className="text-2xl font-semibold text-[#2176FF]">3. Third-Party Services</h2>
            <div className="overflow-x-auto">
              <table className="w-full border-collapse">
                <thead>
                  <tr className="border-b border-white/10">
                    <th className="text-left py-2 px-4">Service</th>
                    <th className="text-left py-2 px-4">Purpose</th>
                    <th className="text-left py-2 px-4">Privacy Policy</th>
                  </tr>
                </thead>
                <tbody className="text-gray-300">
                  <tr className="border-b border-white/5">
                    <td className="py-2 px-4">Google OAuth / Firebase Auth</td>
                    <td className="py-2 px-4">Sign-in with Google</td>
                    <td className="py-2 px-4">policies.google.com/privacy</td>
                  </tr>
                  <tr className="border-b border-white/5">
                    <td className="py-2 px-4">Google Gemini AI</td>
                    <td className="py-2 px-4">Natural language itinerary generation</td>
                    <td className="py-2 px-4">policies.google.com/privacy</td>
                  </tr>
                  <tr className="border-b border-white/5">
                    <td className="py-2 px-4">Google Maps & Places API</td>
                    <td className="py-2 px-4">Maps, pins, place data, photos</td>
                    <td className="py-2 px-4">policies.google.com/privacy</td>
                  </tr>
                  <tr>
                    <td className="py-2 px-4">Google Distance Matrix API</td>
                    <td className="py-2 px-4">Transport distance and time</td>
                    <td className="py-2 px-4">policies.google.com/privacy</td>
                  </tr>
                </tbody>
              </table>
            </div>
            <p className="text-gray-300 leading-relaxed">
              We do not sell your data to any third party.
            </p>
          </section>

          <section className="space-y-4">
            <h2 className="text-2xl font-semibold text-[#2176FF]">4. Data Retention</h2>
            <p className="text-gray-300 leading-relaxed">
              Your account and saved itineraries are retained until you delete your account. You can delete
              your account at any time from Profile → Delete Account, which permanently removes all
              associated data from our database.
            </p>
          </section>

          <section className="space-y-4">
            <h2 className="text-2xl font-semibold text-[#2176FF]">5. Your Rights</h2>
            <ul className="list-disc list-inside space-y-2 text-gray-300">
              <li><strong>Access:</strong> View your profile and saved trips within the app at any time.</li>
              <li><strong>Correction:</strong> Edit your name and password from the Profile screen.</li>
              <li><strong>Deletion:</strong> Delete your account and all data via the Profile screen.</li>
              <li><strong>Data portability:</strong> Contact us at the email above to request a copy of your stored data.</li>
            </ul>
          </section>

          <section className="space-y-4">
            <h2 className="text-2xl font-semibold text-[#2176FF]">6. Children's Privacy</h2>
            <p className="text-gray-300 leading-relaxed">
              TravelLanka is not directed at children under 13. We do not knowingly collect data from
              children under 13.
            </p>
          </section>

          <section className="space-y-4">
            <h2 className="text-2xl font-semibold text-[#2176FF]">7. Security</h2>
            <p className="text-gray-300 leading-relaxed">
              All API communication uses HTTPS. Passwords are hashed using bcrypt. Access tokens are
              short-lived JWTs stored securely on device.
            </p>
          </section>

          <section className="space-y-4">
            <h2 className="text-2xl font-semibold text-[#2176FF]">8. Changes to This Policy</h2>
            <p className="text-gray-300 leading-relaxed">
              We will update this page and revise the effective date if the policy changes. Continued use
              after changes constitutes acceptance.
            </p>
          </section>
        </div>
      </div>
    </div>
  );
}
