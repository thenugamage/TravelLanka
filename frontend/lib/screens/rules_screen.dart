import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class RulesScreen extends StatelessWidget {
  const RulesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0E1320),
      appBar: AppBar(
        backgroundColor: const Color(0xFF141115),
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new,
              color: Color(0xFF33A1FD), size: 18),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Rules & Regulations',
          style: TextStyle(
              color: Color(0xFFFDFFFC),
              fontSize: 16,
              fontWeight: FontWeight.w700),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
              height: 1,
              color: const Color(0xFF2176FF).withValues(alpha: 0.2)),
        ),
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              'assets/images/other-fuctions-screen-bg.png',
              fit: BoxFit.cover,
            ),
          ),
          Positioned.fill(
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x66E0ECFF), Color(0x9933A1FD)],
                  stops: [0.5, 1.0],
                ),
              ),
            ),
          ),
          ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
        children: [
          _buildInfoBanner(),
          const SizedBox(height: 16),
          _buildSection(
            icon: Icons.flight_land_outlined,
            color: const Color(0xFF33A1FD),
            title: 'Entry & Visa Requirements',
            items: const [
              'Most nationalities require a Sri Lanka Electronic Travel Authorisation (ETA) prior to arrival.',
              'ETA is valid for 30 days (double entry) and can be extended to 90 days at the Department of Immigration.',
              'Passport must be valid for at least 6 months beyond your intended stay.',
              'Yellow fever vaccination certificate required if arriving from endemic countries.',
              'Apply online via the official ETA portal at eta.gov.lk.',
            ],
          ),
          _buildSection(
            icon: Icons.account_balance_outlined,
            color: const Color(0xFF40C9A2),
            title: 'Cultural & Religious Sites',
            items: const [
              'Remove shoes and hats before entering temples, mosques, and kovils.',
              'Dress modestly — cover shoulders and knees at all religious sites.',
              'Photography may be restricted inside certain temples; always ask first.',
              'Posing disrespectfully with or turning your back to Buddha statues is illegal and can lead to arrest.',
              'Maintain silence and respectful behaviour inside places of worship.',
              'Offerings of flowers are welcome; avoid offering non-vegetarian food at temples.',
            ],
          ),
          _buildSection(
            icon: Icons.forest_outlined,
            color: const Color(0xFFA3F7B5),
            title: 'Wildlife & National Parks',
            items: const [
              'Entry permits are required for all national parks — book in advance during peak season.',
              'Strictly forbidden to feed, disturb, or approach wild animals.',
              'Off-road driving outside designated safari tracks is prohibited.',
              'Drone flying in national parks and reserves requires special permits.',
              'Collecting flora, fauna, minerals, or rocks from reserves is illegal.',
              'Littering in nature reserves carries heavy fines.',
            ],
          ),
          _buildSection(
            icon: Icons.beach_access_outlined,
            color: const Color(0xFFFFBE0B),
            title: 'Beach & Water Safety',
            items: const [
              'Many beaches have strong currents — swim only within flagged safe zones.',
              'Sea turtle nesting sites are protected; do not disturb nesting turtles or eggs.',
              'Coral reef damage (standing on, touching) is illegal and subject to fines.',
              'Nudity on public beaches is prohibited.',
              'Lifeguards are present only at select beaches; always exercise caution.',
            ],
          ),
          _buildSection(
            icon: Icons.directions_car_outlined,
            color: const Color(0xFFFF8C42),
            title: 'Transport & Road Rules',
            items: const [
              'Drive on the left side of the road.',
              'International driving licences are accepted; a Sri Lankan permit may be required for extended stays.',
              'Seatbelts are mandatory for all passengers.',
              'Using a mobile phone while driving is illegal.',
              'Speed limits: 100 km/h on expressways, 70 km/h on highways, 50 km/h in towns.',
              'Always agree on a tuk-tuk fare before boarding, or request the meter.',
            ],
          ),
          _buildSection(
            icon: Icons.no_drinks_outlined,
            color: const Color(0xFFE040FB),
            title: 'Alcohol & Substances',
            items: const [
              'Alcohol sales are prohibited on Poya (full moon) days and certain national holidays.',
              'Drinking alcohol in public spaces is prohibited.',
              'Minimum legal drinking age is 21 years.',
              'Drug possession and trafficking carries severe penalties including life imprisonment.',
            ],
          ),
          _buildSection(
            icon: Icons.emergency_outlined,
            color: Colors.redAccent,
            title: 'Emergency Contacts',
            items: const [
              'Police: 119',
              'Ambulance / Fire: 110',
              'Tourist Police Hotline: +94 11 2 421 052',
              'Sri Lanka Tourism Development Authority: 1912',
              'National Hospital Colombo: +94 11 2 691 111',
            ],
            isEmergency: true,
          ),
          const SizedBox(height: 8),
          _buildLinkCard(
            title: 'Official Sri Lanka Tourism',
            subtitle: 'srilanka.travel',
            color: const Color(0xFF33A1FD),
            url: 'https://www.srilanka.travel',
          ),
          const SizedBox(height: 8),
          _buildLinkCard(
            title: 'ETA Application Portal',
            subtitle: 'eta.gov.lk',
            color: const Color(0xFF40C9A2),
            url: 'https://www.eta.gov.lk',
          ),
        ],
          ),
        ],
      ),
    );
  }

  Widget _buildInfoBanner() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF2176FF).withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: const Color(0xFF2176FF).withValues(alpha: 0.35)),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, color: Color(0xFF33A1FD), size: 18),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Sri Lanka is a welcoming country with rich culture and traditions. '
              'Respecting local laws and customs ensures a safe and enjoyable experience for everyone.',
              style: TextStyle(
                  color: Color(0xFFCCCCCC), fontSize: 13, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSection({
    required IconData icon,
    required Color color,
    required String title,
    required List<String> items,
    bool isEmergency = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF1A2035),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: color.withValues(alpha: 0.15),
                    ),
                    child: Icon(icon, color: color, size: 16),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        color: color,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Container(height: 1, color: const Color(0xFF2A3350)),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: items
                    .map((item) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Container(
                                  width: 5,
                                  height: 5,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: isEmergency
                                        ? Colors.redAccent
                                        : color.withValues(alpha: 0.7),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  item,
                                  style: TextStyle(
                                    color: isEmergency
                                        ? const Color(0xFFFFAAAA)
                                        : const Color(0xFFCCCCCC),
                                    fontSize: 13,
                                    height: 1.4,
                                    fontWeight: isEmergency
                                        ? FontWeight.w600
                                        : FontWeight.normal,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ))
                    .toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLinkCard({
    required String title,
    required String subtitle,
    required Color color,
    required String url,
  }) {
    return GestureDetector(
      onTap: () async {
        final uri = Uri.parse(url);
        if (await canLaunchUrl(uri)) {
          launchUrl(uri, mode: LaunchMode.externalApplication);
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            Icon(Icons.language_outlined, color: color, size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          color: Color(0xFFFDFFFC),
                          fontSize: 13,
                          fontWeight: FontWeight.w600)),
                  Text(subtitle,
                      style: TextStyle(
                          color: color.withValues(alpha: 0.8), fontSize: 11)),
                ],
              ),
            ),
            Icon(Icons.open_in_new_outlined, color: color, size: 16),
          ],
        ),
      ),
    );
  }
}
