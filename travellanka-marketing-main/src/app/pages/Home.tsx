import { Hero } from '../components/Hero';
import { Features } from '../components/Features';
import { HowItWorks } from '../components/HowItWorks';
import { AppScreens } from '../components/AppScreens';
import { Destinations } from '../components/Destinations';
import { Stats } from '../components/Stats';
import { DownloadCTA } from '../components/DownloadCTA';

export function Home() {
  return (
    <>
      <Hero />
      <Features />
      <HowItWorks />
      <AppScreens />
      <Destinations />
      <Stats />
      <DownloadCTA />
    </>
  );
}
