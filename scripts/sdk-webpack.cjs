'use strict';

const { resolve } = require('node:path');
const { pathToFileURL } = require('node:url');

module.exports = async ({ bundle }) => {
    if (!/^(word|cell|slide):(min|all)$/.test(bundle))
        throw new Error(`Unknown OfficeFish SDK bundle: ${bundle}`);

    const factory = pathToFileURL(resolve('webpack.sdk.factory.mjs'));
    const { sdkConfig } = await import(factory.href);
    const [editor] = bundle.split(':');
    const config = sdkConfig(editor).find(candidate => candidate.name === bundle);
    if (!config)
        throw new Error(`Euro-Office has no Webpack configuration for ${bundle}`);

    // The SDK factory selects the production minifier. Use it without a worker pool.
    for (const minifier of config.optimization.minimizer)
        minifier.options.parallel = false;
    config.parallelism = 1;
    config.cache = false;
    return config;
};
