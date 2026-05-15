import { Link } from 'react-router';
import { Building2, FileText, ArrowLeft } from 'lucide-react';

const sections = [
  {
    title: '1. Acceptance of Terms',
    content: [
      {
        subtitle: 'Agreement',
        text: 'By accessing or using StayEasy ("the Platform"), you agree to be bound by these Terms of Service ("Terms"). If you do not agree to these Terms, please do not use the Platform.',
      },
      {
        subtitle: 'Demo Platform',
        text: 'StayEasy is a demonstration and prototype platform built for academic purposes. It does not facilitate real hotel bookings or process real financial transactions. All hotel listings, prices, and availability shown are fictional demo data.',
      },
    ],
  },
  {
    title: '2. Description of Service',
    content: [
      {
        subtitle: 'Platform Purpose',
        text: 'StayEasy provides a simulated hotel search and booking interface for the purpose of demonstrating user interface design, frontend development techniques, and Firebase integration.',
      },
      {
        subtitle: 'No Real Bookings',
        text: 'No actual hotel reservations are made through StayEasy. Any "bookings" you complete within the platform are simulated for demonstration purposes only and have no legal or commercial effect.',
      },
      {
        subtitle: 'No Real Payments',
        text: 'StayEasy does not process or store any payment card information. Any pricing displayed is for demonstration purposes only.',
      },
    ],
  },
  {
    title: '3. User Accounts',
    content: [
      {
        subtitle: 'Registration',
        text: 'You may sign in to StayEasy using your Google account via Firebase Authentication. You are responsible for maintaining the confidentiality of your account credentials.',
      },
      {
        subtitle: 'Accurate Information',
        text: 'You agree to provide accurate and current information when using the Platform. You must not impersonate any person or entity or misrepresent your affiliation with any person or entity.',
      },
      {
        subtitle: 'Account Security',
        text: 'You are responsible for all activities that occur under your account. You agree to notify us immediately of any unauthorised use of your account.',
      },
    ],
  },
  {
    title: '4. Acceptable Use',
    content: [
      {
        subtitle: 'Permitted Use',
        text: 'You may use StayEasy for personal, non-commercial, academic, and demo-evaluation purposes.',
      },
      {
        subtitle: 'Prohibited Activities',
        text: 'You agree not to: (a) use the Platform for any unlawful purpose; (b) attempt to gain unauthorised access to any part of the Platform; (c) use automated tools to scrape, crawl, or extract data; (d) transmit malware, viruses, or harmful code; (e) interfere with or disrupt the Platform\'s infrastructure.',
      },
      {
        subtitle: 'No Commercial Exploitation',
        text: 'You may not reproduce, resell, or commercially exploit any part of the Platform without our prior written consent.',
      },
    ],
  },
  {
    title: '5. Intellectual Property',
    content: [
      {
        subtitle: 'Ownership',
        text: 'All content, design, code, and materials on StayEasy are the property of the StayEasy project and its contributors, unless otherwise stated. All rights are reserved.',
      },
      {
        subtitle: 'Third-Party Attributions',
        text: 'StayEasy uses open-source libraries and third-party assets. Attributions for third-party content are provided in the ATTRIBUTIONS.md file within the project repository.',
      },
      {
        subtitle: 'Trademarks',
        text: 'The StayEasy name and logo are trademarks of the StayEasy project. Firebase and Google are trademarks of Google LLC. All other trademarks belong to their respective owners.',
      },
    ],
  },
  {
    title: '6. Disclaimers & Limitation of Liability',
    content: [
      {
        subtitle: '"As Is" Basis',
        text: 'StayEasy is provided on an "as is" and "as available" basis without warranties of any kind, either express or implied, including but not limited to warranties of merchantability, fitness for a particular purpose, or non-infringement.',
      },
      {
        subtitle: 'No Liability for Demo Data',
        text: 'All hotel listings, prices, reviews, and availability shown in StayEasy are fictional. We make no representations about the accuracy or completeness of this data.',
      },
      {
        subtitle: 'Limitation of Liability',
        text: 'To the fullest extent permitted by applicable law, StayEasy and its contributors shall not be liable for any indirect, incidental, special, consequential, or punitive damages arising from your use of the Platform.',
      },
    ],
  },
  {
    title: '7. Third-Party Services',
    content: [
      {
        subtitle: 'Firebase & Google',
        text: 'StayEasy integrates Firebase services provided by Google LLC. Your use of these services is subject to Google\'s Terms of Service and Privacy Policy. We are not responsible for the practices of Google or any other third-party service provider.',
      },
      {
        subtitle: 'External Links',
        text: 'The Platform may contain links to external websites. We have no control over, and assume no responsibility for, the content or practices of any third-party websites.',
      },
    ],
  },
  {
    title: '8. Termination',
    content: [
      {
        subtitle: 'By You',
        text: 'You may stop using the Platform at any time. You may also request deletion of your account by contacting us.',
      },
      {
        subtitle: 'By Us',
        text: 'We reserve the right to suspend or terminate your access to StayEasy at any time, without notice, if we believe you have violated these Terms or for any other reason at our discretion.',
      },
    ],
  },
  {
    title: '9. Changes to These Terms',
    content: [
      {
        subtitle: 'Updates',
        text: 'We may update these Terms from time to time. Continued use of the Platform after any changes constitutes your acceptance of the updated Terms. We will update the "Last updated" date above when changes are made.',
      },
    ],
  },
  {
    title: '10. Governing Law',
    content: [
      {
        subtitle: 'Jurisdiction',
        text: 'These Terms shall be governed by and construed in accordance with applicable laws. Any disputes arising from these Terms or your use of the Platform shall be subject to the exclusive jurisdiction of the competent courts.',
      },
    ],
  },
  {
    title: '11. Contact',
    content: [
      {
        subtitle: 'Get in Touch',
        text: 'If you have any questions about these Terms, please contact us at: thenugamage123@gmail.com',
      },
    ],
  },
];

export function TermsOfServicePage() {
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
              <FileText size={20} className="text-white" />
            </div>
            <div className="flex items-center gap-2.5">
              <div className="w-7 h-7 rounded-lg flex items-center justify-center flex-shrink-0" style={{ backgroundColor: 'rgba(255,255,255,0.12)' }}>
                <Building2 size={15} className="text-white" />
              </div>
              <span className="text-white font-bold" style={{ fontSize: '1rem' }}>StayEasy</span>
            </div>
          </div>
          <h1 className="text-white font-bold mb-3" style={{ fontSize: 'clamp(2rem, 5vw, 2.75rem)', lineHeight: 1.15 }}>
            Terms of Service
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
            Please read these Terms of Service carefully before using <strong>StayEasy</strong>. These Terms govern your access to and use of the StayEasy platform. StayEasy is a <strong>demo and academic prototype</strong> — it does not provide real hotel bookings, process real payments, or operate as a commercial service.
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
          <FileText size={18} className="flex-shrink-0 mt-0.5" style={{ color: '#0F4C5C' }} />
          <p style={{ color: '#374151', fontSize: '0.875rem', lineHeight: 1.65 }}>
            StayEasy is a demo platform intended for academic and prototype use only. It is not for commercial use and does not process real payments or real hotel reservations.
          </p>
        </div>

        <div className="mt-8 flex flex-col sm:flex-row items-center justify-between gap-3" style={{ color: '#9ca3af', fontSize: '0.8125rem' }}>
          <span>© 2025 StayEasy Demo Platform</span>
          <div className="flex items-center gap-4">
            <Link to="/privacy" style={{ color: '#0F4C5C' }} className="hover:underline">Privacy Policy</Link>
            <Link to="/" style={{ color: '#0F4C5C' }} className="hover:underline">Home</Link>
          </div>
        </div>
      </div>
    </div>
  );
}
