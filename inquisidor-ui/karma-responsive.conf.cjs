module.exports = config => config.set({
  frameworks: ['jasmine'],
  plugins: [require('karma-jasmine'), require('karma-chrome-launcher'), require('karma-coverage')],
  reporters: ['progress'],
  customLaunchers: {
    ChromeDesktop: { base: 'ChromeHeadless', flags: ['--window-size=1280,900'] },
    ChromeMobile: { base: 'ChromeHeadless', flags: ['--window-size=375,812'] }
  }
});
