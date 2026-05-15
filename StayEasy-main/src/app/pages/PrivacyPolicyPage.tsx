import { Link } from 'react-router';
import { Building2, Shield, ArrowLeft } from 'lucide-react';

const sections = [
  {
    title: '1. Information We Collect',
    content: [
      {
        subtitle: 'Account Information',
        text: 'When you register or sign in, we collect your name, email address, and profile photo through Google Sign-In (powered by Firebase Authentication). We do not store your Google password.',
      },
      {
        subtitle: 'Usage Data',
        text: 'We collect information about how you interact with StayEasy, including pages visited, search queries entered, hotels viewed, and bookings made within the demo platform.',
      },
      {
        subtitle: 'Device & Technical Data',
        text: 'We automatically collect your IP address, browser type, operating system, and device identifiers to operate and improve the platform.',
      },
      {
        subtitle: 'Locally Stored Data',
        text: 'StayEasy stores your preferences, saved hotels, and booking history in your browser\'s localStorage. This data remains on your device and is not transmitted to our servers.',
      },
    ],
  },
  {
    title: '2. How We Use Your Information',
    content: [
      {
        subtitle: 'Platform Operation',
        text: 'We use your information to authenticate you, display personalised content, and enable core features such as saving hotels and managing demo bookings.',
      },
      {
        subtitle: 'Analytics & Improvement',
        text: 'Aggregated, anonymised usage data helps us understand how people use StayEasy so we can improve the user experience and fix issues.',
      },
      {
        subtitle: 'Security',
        text: 'We monitor usage patterns to detect and prevent unauthorised access, abuse, or fraudulent activity on the platform.',
      },
    ],
  },
  {
    title: '3. Firebase & Google Services',
    content: [
      {
        subtitle: 'Firebase Authentication',
        text: 'StayEasy uses Firebase Authentication to manage sign-in. When you sign in with Google, Firebase receives and processes your authentication tokens in accordance with Google\'s Privacy Policy.',
      },
      {
        subtitle: 'Firebase Analytics',
        text: 'We may use Firebase Analytics to collect anonymised event data. This data is processed by Google in accordance with Google\'s data-processing terms.',
      },
      {
        subtitle: 'Google\'s Privacy Policy',
        text: 'Google\'s services are governed by Google\'s Privacy Policy, available at https://policies.google.com/privacy. By using StayEasy, you also agree to Google\'s terms as they apply to the Firebase services we use.',
      },
    ],
  },
  {
    title: '4. Data Sharing & Disclosure',
    content: [
      {
        subtitle: 'We Do Not Sell Your Data',
        text: 'StayEasy does not sell, rent, or trade your personal information to third parties for marketing purposes.',
      },
      {
        subtitle: 'Service Providers',
        text: 'We share data only with trusted service providers (such as Google/Firebase) who process it on our behalf under strict confidentiality obligations.',
      },
      {
        subtitle: 'Legal Requirements',
        text: 'We may disclose information if required by law, regulation, or a valid legal process, or to protect the rights, safety, or property of StayEasy or its users.',
      },
    ],
  },
  {
    title: '5. Data Retention',
    content: [
      {
        subtitle: 'Account Data',
        text: 'Authentication records held by Firebase are retained for as long as your account is active. You may request deletion at any time by contacting us.',
      },
      {
        subtitle: 'Local Storage',
        text: 'Data stored in your browser\'s localStorage persists until you clear your browser data or explicitly remove it through the platform settings.',
      },
    ],
  },
  {
    title: '6. Your Rights',
    content: [
      {
        subtitle: 'Access & Correction',
        text: 'You may request a copy of personal data we hold about you and ask us to correct any inaccuracies.',
      },
      {
        subtitle: 'Deletion',
        text: 'You may request the deletion of your account and associated personal data. Contact us at the email below to submit a deletion request.',
      },
      {
        subtitle: 'Withdraw Consent',
        text: 'You may withdraw consent for data processing at any time. Withdrawing consent may limit your ability to use certain features of StayEasy.',
      },
    ],
  },
  {
    title: '7. Security',
    content: [
      {
        subtitle: 'Protective Measures',
        text: 'We implement industry-standard security measures including HTTPS encryption and Firebase\'s built-in security rules to protect your data.',
      },
      {
        subtitle: 'No Guarantee',
        text: 'No method of transmission over the internet is 100% secure. While we strive to protect your data, we cannot guarantee absolute security.',
      },
    ],
  },
  {
    title: '8. Children\'s Privacy',
    content: [
      {
        subtitle: 'Age Restriction',
        text: 'StayEasy is not directed at children under the age of 13. We do not knowingly collect personal information from children under 13. If you believe a child has provided us with personal information, please contact us immediately.',
      },
    ],
  },
  {
    title: '9. Changes to This Policy',
    content: [
      {
        subtitle: 'Updates',
        text: 'We may update this Privacy Policy from time to time. We will notify you of significant changes by updating the "Last Updated" date below and, where appropriate, by posting a notice on the platform.',
      },
    ],
  },
  {
    title: '10. Contact Us',
    content: [
      {
        subtitle: 'Questions or Requests',
        text: 'If you have questions about this Privacy Policy or want to exercise your rights, please contact us at: thenugamage123@gmail.com',
      },
    ],
  },
];

export function PrivacyPolicyPage() {
  return (
    <div style={{ backgroundColor: '#F8FAFC', fontFamily: "'DM Sans', sans-serif", minHeight: '100vh' }}>
      {/* Hero */}
      <div style={{ background: 'linear-gradient(135deg, #0F4C5C 0%, #0c3d4a 60%, #155e74 100%)' }}>
        <div className="max-w-4xl mx-auto px-4 sm:px-6 py-16">
          <Link
            to="/"
            className="inline-flex items-center gap-2 mb-8 transition-colors"
            style={{ color: 'rgba(255,255,255,0.55)', fontSize: '0.875rem' }}
            onMouseEnter={e => (e.currentTarget.style.color = 'rgba(255,255,255,0.9)')}
            onMouseLeave={e => (e.currentTarget.style.color = 'rgba(255,255,255,0.55)')}
          >
            <ArrowLeft size={16} />
            Back to StayEasy
          </Link>
          <div className="flex items-center gap-3 mb-5">
            <div className="w-10 h-10 rounded-xl flex items-center justify-center flex-shrink-0" style={{ backgroundColor: '#FF8C42' }}>
              <Shield size={20} className="text-white" />
            </div>
            <div className="flex items-center gap-2.5">
              <div className="w-7 h-7 rounded-lg flex items-center justify-center flex-shrink-0" style={{ backgroundColor: 'rgba(255,255,255,0.12)' }}>
                <Building2 size={15} className="text-white" />
              </div>
              <span className="text-white font-bold" style={{ fontSize: '1rem' }}>StayEasy</span>
            </div>
          </div>
          <h1 className="text-white font-bold mb-3" style={{ fontSize: 'clamp(2rem, 5vw, 2.75rem)', lineHeight: 1.15 }}>
            Privacy Policy
          </h1>
          <p style={{ color: 'rgba(255,255,255,0.55)', fontSize: '0.9375rem' }}>
            Last updated: May 8, 2025 &nbsp;·&nbsp; Effective: May 8, 2025
          </p>
        </div>
      </div>

      {/* Content */}
      <div className="max-w-4xl mx-auto px-4 sm:px-6 py-12">
        {/* Intro */}
        <div className="rounded-2xl p-6 mb-8" style={{ backgroundColor: '#fff', border: '1px solid rgba(15,76,92,0.1)', boxShadow: '0 1px 4px rgba(0,0,0,0.04)' }}>
          <p style={{ color: '#374151', fontSize: '0.9375rem', lineHeight: 1.75 }}>
            Welcome to <strong>StayEasy</strong>, a demo hotel booking platform built for academic and prototype purposes.
            This Privacy Policy explains how we collect, use, and protect information when you use our platform.
            StayEasy uses <strong>Firebase</strong> (a Google service) for authentication and other backend features.
            By using StayEasy, you agree to the practices described in this policy.
          </p>
        </div>

        {/* Sections */}
        <div className="space-y-6">
          {sections.map(section => (
            <div
              key={section.title}
              className="rounded-2xl p-6"
              style={{ backgroundColor: '#fff', border: '1px solid rgba(15,76,92,0.08)', boxShadow: '0 1px 4px rgba(0,0,0,0.03)' }}
            >
              <h2 className="font-bold mb-5" style={{ color: '#0F4C5C', fontSize: '1.0625rem' }}>
                {section.title}
              </h2>
              <div className="space-y-4">
                {section.content.map(item => (
                  <div key={item.subtitle}>
                    <h3 className="font-semibold mb-1" style={{ color: '#1f2937', fontSize: '0.9375rem' }}>
                      {item.subtitle}
                    </h3>
                    <p style={{ color: '#6b7280', fontSize: '0.9rem', lineHeight: 1.7 }}>
                      {item.text}
                    </p>
                  </div>
                ))}
              </div>
            </div>
          ))}
        </div>

        {/* Footer note */}
        <div className="mt-8 rounded-2xl p-5 flex items-start gap-3" style={{ backgroundColor: 'rgba(15,76,92,0.06)', border: '1px solid rgba(15,76,92,0.12)' }}>
          <Shield size={18} className="flex-shrink-0 mt-0.5" style={{ color: '#0F4C5C' }} />
          <p style={{ color: '#374151', fontSize: '0.875rem', lineHeight: 1.65 }}>
            StayEasy is a demo platform intended for academic and prototype use only. It is not for commercial use and does not process real payments or real hotel reservations.
          </p>
        </div>

        <div className="mt-8 flex flex-col sm:flex-row items-center justify-between gap-3" style={{ color: '#9ca3af', fontSize: '0.8125rem' }}>
          <span>© 2025 StayEasy Demo Platform</span>
          <div className="flex items-center gap-4">
            <Link to="/terms" style={{ color: '#0F4C5C' }} className="hover:underline">Terms of Service</Link>
            <Link to="/" style={{ color: '#0F4C5C' }} className="hover:underline">Home</Link>
          </div>
        </div>
      </div>
    </div>
  );
}
