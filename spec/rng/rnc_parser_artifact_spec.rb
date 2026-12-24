# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Rng::RncParser do
  describe 'PARG grammar artifact' do
    it 'is committed and in sync with rnc.parg' do
      sync_message = 'run `rake parg` to (re)generate the shipped artifact'
      expect(File).to exist(described_class::ARTIFACT_PATH), sync_message

      envelope = JSON.parse(
        File.read(described_class::ARTIFACT_PATH, encoding: 'UTF-8')
      )
      source = File.read(described_class::GRAMMAR_PATH, encoding: 'UTF-8')
      stale = 'grammar/rnc.artifact.json is stale; run `rake parg`'
      expect(envelope['source']).to eq(source), stale
    end

    it 'is the artifact the parser actually loads' do
      expect(described_class.artifact.path)
        .to eq(described_class::ARTIFACT_PATH)
    end
  end
end
