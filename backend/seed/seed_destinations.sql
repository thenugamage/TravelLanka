-- Week 4: Expanded Sri Lanka Destinations Dataset
-- 50+ authentic destinations across all categories

-- Clear existing sample data
TRUNCATE TABLE destinations CASCADE;

-- Reset sequence
ALTER SEQUENCE destinations_id_seq RESTART WITH 1;

-- BEACHES (10 destinations)
INSERT INTO destinations (name, category, description, district, latitude, longitude, estimated_duration_hours, entrance_fee_foreign, average_activity_cost, best_season) VALUES
('Unawatuna Beach', 'beach', 'Crescent-shaped golden beach perfect for swimming and snorkeling. Popular with tourists and locals alike.', 'Galle', 6.0103, 80.2494, 4.0, 0, 2000, 'November to April'),
('Mirissa Beach', 'beach', 'Stunning beach town famous for whale watching, surfing, and beach parties. Palm-fringed paradise.', 'Matara', 5.9467, 80.4589, 5.0, 0, 3000, 'November to April'),
('Arugam Bay', 'beach', 'World-renowned surf destination on the east coast. Laid-back vibe with excellent waves.', 'Ampara', 6.8408, 81.8356, 6.0, 0, 3500, 'April to September'),
('Bentota Beach', 'beach', 'Upscale beach resort area with water sports, turtle hatchery, and luxury hotels.', 'Galle', 6.4260, 79.9957, 4.0, 0, 4000, 'November to April'),
('Nilaveli Beach', 'beach', 'Pristine white sand beach in the north with crystal-clear waters. Less crowded paradise.', 'Trincomalee', 8.7045, 81.1953, 5.0, 0, 2500, 'March to September'),
('Tangalle Beach', 'beach', 'Peaceful southern beach with rock pools and stunning sunsets. Great for relaxation.', 'Hambantota', 6.0235, 80.7965, 4.0, 0, 2000, 'November to April'),
('Hikkaduwa Beach', 'beach', 'Vibrant beach town with coral reefs, nightlife, and surfing. Turtle watching opportunities.', 'Galle', 6.1408, 80.1031, 5.0, 0, 3000, 'November to April'),
('Pasikuda Beach', 'beach', 'Shallow turquoise bay perfect for families. Safe swimming and water sports.', 'Batticaloa', 7.9361, 81.5561, 4.0, 0, 2500, 'April to September'),
('Uppuveli Beach', 'beach', 'Calm beach near Trincomalee with diving and snorkeling. Pigeon Island nearby.', 'Trincomalee', 8.6064, 81.2183, 4.0, 0, 2500, 'March to September'),
('Weligama Beach', 'beach', 'Beginner-friendly surf beach with stilt fishermen. Sandy bay ideal for learning to surf.', 'Matara', 5.9728, 80.4292, 4.0, 0, 2500, 'November to April');

-- CULTURAL & HISTORICAL (15 destinations)
INSERT INTO destinations (name, category, description, district, latitude, longitude, estimated_duration_hours, entrance_fee_foreign, average_activity_cost, best_season) VALUES
('Sigiriya Rock Fortress', 'historical', 'Ancient rock fortress and UNESCO site. Stunning frescoes and summit views. Must-visit monument.', 'Matale', 7.9570, 80.7603, 4.0, 5400, 1000, 'Year-round'),
('Temple of the Tooth', 'cultural', 'Sacred Buddhist temple housing tooth relic of Buddha. Heart of Sri Lankan Buddhism.', 'Kandy', 7.2936, 80.6411, 3.0, 2000, 500, 'Year-round'),
('Galle Fort', 'historical', 'Dutch colonial fort with charming streets, boutiques, and ocean views. UNESCO World Heritage.', 'Galle', 6.0328, 80.2170, 3.0, 0, 1500, 'Year-round'),
('Anuradhapura Ancient City', 'historical', 'Sacred city with ancient stupas, monasteries, and Sri Maha Bodhi tree. UNESCO site.', 'Anuradhapura', 8.3114, 80.4037, 6.0, 3500, 1000, 'Year-round'),
('Polonnaruwa Ancient City', 'historical', 'Medieval capital with royal palace ruins, Buddha statues, and ancient reservoirs.', 'Polonnaruwa', 7.9403, 81.0188, 5.0, 3500, 1000, 'Year-round'),
('Dambulla Cave Temple', 'cultural', 'Five cave temples with 150+ Buddha statues and ancient murals. UNESCO World Heritage.', 'Matale', 7.8569, 80.6483, 2.5, 2000, 500, 'Year-round'),
('Mihintale', 'cultural', 'Birthplace of Buddhism in Sri Lanka. Ancient monastery complex with panoramic views.', 'Anuradhapura', 8.3504, 80.5069, 3.0, 500, 500, 'Year-round'),
('Jaffna Fort', 'historical', 'Restored Dutch fort in the north. Symbol of Jaffna resilience and history.', 'Jaffna', 9.6615, 80.0077, 2.0, 0, 500, 'Year-round'),
('Yapahuwa Rock Fortress', 'historical', 'Lesser-known rock fortress with ornate stone stairway. Ancient capital of Sri Lanka.', 'Kurunegala', 7.8233, 80.3108, 2.5, 500, 500, 'Year-round'),
('Buduruwagala', 'cultural', 'Ancient Buddhist temple with seven colossal standing Buddha statues carved into rock.', 'Monaragala', 6.7597, 81.0917, 1.5, 500, 300, 'Year-round'),
('Koneswaram Temple', 'cultural', 'Ancient Hindu temple on Swami Rock with ocean views. Important pilgrimage site.', 'Trincomalee', 8.5736, 81.2336, 2.0, 0, 300, 'Year-round'),
('Ridi Viharaya', 'cultural', 'Ancient Buddhist temple with silver ore discoveries. Beautiful frescoes and tranquil setting.', 'Kurunegala', 7.3406, 80.5081, 2.0, 500, 300, 'Year-round'),
('Kelaniya Raja Maha Vihara', 'cultural', 'Historic Buddhist temple near Colombo. Beautiful murals depicting Buddha life.', 'Gampaha', 6.9553, 79.9219, 2.0, 0, 300, 'Year-round'),
('Isurumuniya Temple', 'cultural', 'Ancient rock temple in Anuradhapura famous for lovers sculpture and cave paintings.', 'Anuradhapura', 8.3289, 80.3956, 1.5, 500, 300, 'Year-round'),
('Kataragama Temple', 'cultural', 'Multi-religious pilgrimage site sacred to Buddhists, Hindus, and Muslims.', 'Monaragala', 6.4133, 81.3344, 2.5, 0, 500, 'Year-round');

-- NATURE & HILL COUNTRY (12 destinations)
INSERT INTO destinations (name, category, description, district, latitude, longitude, estimated_duration_hours, entrance_fee_foreign, average_activity_cost, best_season) VALUES
('Ella', 'nature', 'Scenic hill country town with stunning hikes, tea plantations, and Nine Arch Bridge.', 'Badulla', 6.8667, 81.0464, 6.0, 0, 2000, 'January to March'),
('Nuwara Eliya', 'nature', 'Colonial hill station known as Little England. Tea estates, cool climate, and gardens.', 'Nuwara Eliya', 6.9497, 80.7891, 5.0, 0, 2500, 'January to March'),
('Horton Plains', 'nature', 'High-altitude national park with Worlds End cliff and Bakers Falls. UNESCO site.', 'Nuwara Eliya', 6.8069, 80.8042, 4.0, 3500, 1000, 'January to March'),
('Knuckles Mountain Range', 'nature', 'UNESCO World Heritage trekking destination. Misty peaks and diverse ecosystems.', 'Kandy', 7.4500, 80.7833, 7.0, 2500, 2000, 'January to March'),
('Adams Peak (Sri Pada)', 'nature', 'Sacred mountain with pilgrimage trail. Sunrise summit climb with footprint shrine.', 'Ratnapura', 6.8097, 80.4989, 8.0, 0, 1500, 'December to April'),
('Sinharaja Rainforest', 'nature', 'UNESCO rainforest reserve with endemic species. Guided treks through pristine jungle.', 'Ratnapura', 6.4008, 80.4656, 5.0, 3000, 2500, 'January to March'),
('Riverston', 'nature', 'Hidden gem in Knuckles with mini worlds end viewpoint. Scenic mountain terrain.', 'Matale', 7.5669, 80.7453, 4.0, 500, 1500, 'January to March'),
('Haputale', 'nature', 'Mountain town with tea estates and Liptons Seat viewpoint. Cool climate retreat.', 'Badulla', 6.7667, 80.9667, 4.0, 0, 1500, 'January to March'),
('Bambarakanda Falls', 'nature', 'Sri Lankas tallest waterfall at 263m. Scenic hike through tea country.', 'Badulla', 6.8167, 80.9833, 3.0, 0, 1000, 'March to May'),
('Lipton Seat', 'nature', 'Viewpoint overlooking five provinces. Named after tea baron Sir Thomas Lipton.', 'Badulla', 6.7556, 80.9481, 2.5, 0, 500, 'January to March'),
('Pattipola', 'nature', 'Highest railway station in Sri Lanka. Gateway to Horton Plains misty landscapes.', 'Nuwara Eliya', 6.8333, 80.8167, 2.0, 0, 500, 'Year-round'),
('Ambewela Farms', 'nature', 'New Zealand-style highland dairy farms. Rolling green hills and fresh dairy products.', 'Nuwara Eliya', 6.8964, 80.8167, 2.0, 0, 1000, 'Year-round');

-- WILDLIFE (8 destinations)
INSERT INTO destinations (name, category, description, district, latitude, longitude, estimated_duration_hours, entrance_fee_foreign, average_activity_cost, best_season) VALUES
('Yala National Park', 'wildlife', 'Premier wildlife park with highest leopard density. Elephants, sloth bears, and birds.', 'Hambantota', 6.3775, 81.5103, 5.0, 4500, 5000, 'February to July'),
('Udawalawe National Park', 'wildlife', 'Elephant park with large herds in open plains. Excellent wildlife viewing year-round.', 'Ratnapura', 6.4725, 80.8789, 4.0, 3500, 4500, 'Year-round'),
('Minneriya National Park', 'wildlife', 'Famous for elephant gathering during dry season. Ancient tank attracts hundreds of elephants.', 'Polonnaruwa', 8.0333, 80.8833, 4.0, 3500, 4000, 'May to October'),
('Wilpattu National Park', 'wildlife', 'Largest national park with leopards, elephants, and unique villus (lakes). Less crowded.', 'Puttalam', 8.5167, 80.0167, 5.0, 3500, 4500, 'February to October'),
('Bundala National Park', 'wildlife', 'Ramsar wetland with migratory birds. Flamingos, elephants, and crocodiles.', 'Hambantota', 6.1833, 81.2000, 3.5, 2500, 3500, 'September to March'),
('Kaudulla National Park', 'wildlife', 'Part of elephant corridor. Large gatherings during dry season around ancient reservoir.', 'Polonnaruwa', 8.1667, 80.8500, 4.0, 3500, 4000, 'August to September'),
('Kumana National Park', 'wildlife', 'Bird paradise on east coast. Lagoons and mangroves attract diverse avian species.', 'Ampara', 6.5667, 81.6833, 4.0, 2500, 3500, 'April to July'),
('Wasgamuwa National Park', 'wildlife', 'Peaceful park with elephants and sloth bears. Dense forest and grasslands.', 'Matale', 7.7333, 80.9333, 4.0, 2500, 3500, 'Year-round');

-- ADVENTURE & ACTIVITIES (5 destinations)
INSERT INTO destinations (name, category, description, district, latitude, longitude, estimated_duration_hours, entrance_fee_foreign, average_activity_cost, best_season) VALUES
('Kithulgala', 'adventure', 'Adventure sports capital. White-water rafting, canyoning, and jungle trekking.', 'Kegalle', 6.9914, 80.4178, 5.0, 0, 4500, 'October to April'),
('Ella Rock', 'adventure', 'Popular hiking trail with panoramic views. 8km round trip through tea plantations.', 'Badulla', 6.8750, 81.0606, 4.0, 0, 500, 'January to March'),
('Nine Arch Bridge', 'adventure', 'Iconic colonial railway bridge in jungle. Train spotting and photography paradise.', 'Badulla', 6.8722, 81.0569, 2.0, 0, 200, 'Year-round'),
('Little Adams Peak', 'adventure', 'Easy scenic hike with 360-degree views. Less challenging than Adams Peak.', 'Badulla', 6.8683, 81.0461, 2.5, 0, 200, 'January to March'),
('Ambuluwawa Tower', 'adventure', 'Spiral tower with religious monuments. Panoramic mountain views from summit.', 'Kandy', 7.2556, 80.6208, 2.5, 500, 500, 'Year-round');

-- CITY & URBAN (5 destinations)
INSERT INTO destinations (name, category, description, district, latitude, longitude, estimated_duration_hours, entrance_fee_foreign, average_activity_cost, best_season) VALUES
('Colombo City', 'city', 'Capital city with colonial architecture, shopping, nightlife, and Galle Face Green.', 'Colombo', 6.9271, 79.8612, 8.0, 0, 3000, 'Year-round'),
('Kandy City', 'city', 'Cultural capital with Temple of the Tooth, Kandy Lake, and traditional dance shows.', 'Kandy', 7.2906, 80.6337, 6.0, 0, 2000, 'Year-round'),
('Jaffna City', 'city', 'Northern cultural hub with Tamil heritage, temples, and unique cuisine.', 'Jaffna', 9.6615, 80.0255, 6.0, 0, 2000, 'Year-round'),
('Gampaha', 'city', 'Commercial city near Colombo. Gateway to Negombo and botanical gardens.', 'Gampaha', 7.0917, 80.0000, 3.0, 0, 1500, 'Year-round'),
('Negombo', 'city', 'Beach town near airport. Dutch canal, fish market, and lagoon.', 'Gampaha', 7.2083, 79.8358, 4.0, 0, 2000, 'Year-round');

COMMIT;
