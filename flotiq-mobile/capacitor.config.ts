import { CapacitorConfig } from '@capacitor/cli';

const config: CapacitorConfig = {
  appId: 'com.softbrilliance.flotiq',
  appName: 'FLOTIQ',
  webDir: 'dist/flotiq-mobile/browser',
  server: {
    androidScheme: 'http'
  },
  plugins: {
    StatusBar: {
      overlaysWebView: false
    }
  }
};

export default config;