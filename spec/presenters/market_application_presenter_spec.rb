# frozen_string_literal: true

require 'rails_helper'

RSpec.describe MarketApplicationPresenter, type: :presenter do
  let(:editor) { create(:editor) }
  let(:public_market) { create(:public_market, :completed, editor:) }
  let(:market_application) { create(:market_application, public_market:) }

  let!(:identity_attr) do
    create(:market_attribute,
      key: 'company_name',
      category_key: 'identite_entreprise',
      subcategory_key: 'identification',
      public_markets: [public_market])
  end

  let!(:exclusion_attr) do
    create(:market_attribute,
      key: 'exclusion_question',
      category_key: 'exclusion_criteria',
      subcategory_key: 'exclusion_criteria',
      public_markets: [public_market])
  end

  let!(:economic_attr) do
    create(:market_attribute,
      key: 'turnover',
      category_key: 'economic_capacities',
      subcategory_key: 'financial_capacity',
      public_markets: [public_market])
  end

  subject(:presenter) { described_class.new(market_application) }

  describe '#market_types_label' do
    it 'returns localized market type codes joined by comma' do
      label = presenter.market_types_label
      expect(label).to be_a(String)
      expect(label).to be_present
    end

    it 'memoizes the result' do
      expect(presenter.market_types_label).to equal(presenter.market_types_label)
    end
  end

  describe '#stepper_steps' do
    it 'returns categories plus summary as symbols' do
      expected_steps = %i[identite_entreprise exclusion_criteria economic_capacities summary]
      expect(presenter.stepper_steps).to match_array(expected_steps)
    end

    it 'includes summary as the last step' do
      expect(presenter.stepper_steps.last).to eq(:summary)
    end

    context 'with no market attributes' do
      let(:empty_market) { create(:public_market, :completed, editor:) }
      let(:empty_application) { create(:market_application, public_market: empty_market) }
      let(:empty_presenter) { described_class.new(empty_application) }

      it 'returns only summary' do
        expect(empty_presenter.stepper_steps).to eq([:summary])
      end
    end
  end

  describe '#wizard_steps' do
    it 'returns fixed steps, subcategories, and summary' do
      expected_steps = %i[
        api_data_recovery_status
        market_information
        identification
        exclusion_criteria
        financial_capacity
        summary
      ]
      expect(presenter.wizard_steps).to match_array(expected_steps)
    end

    it 'removes duplicates with uniq' do
      create(:market_attribute,
        key: 'another_field',
        category_key: 'identite_entreprise',
        subcategory_key: 'identification',
        public_markets: [public_market])

      identification_count = presenter.wizard_steps.count(:identification)
      expect(identification_count).to eq(1)
    end
  end

  describe '#parent_category_for' do
    it 'returns correct parent category for a subcategory' do
      expect(presenter.parent_category_for('identification')).to eq('identite_entreprise')
      expect(presenter.parent_category_for('exclusion_criteria')).to eq('exclusion_criteria')
      expect(presenter.parent_category_for('financial_capacity')).to eq('economic_capacities')
    end

    it 'handles symbol input' do
      expect(presenter.parent_category_for(:identification)).to eq('identite_entreprise')
    end

    it 'returns special case for market_information' do
      expect(presenter.parent_category_for('market_information')).to eq('identite_entreprise')
      expect(presenter.parent_category_for(:market_information)).to eq('identite_entreprise')
    end

    it 'returns nil for unknown subcategory' do
      expect(presenter.parent_category_for('unknown_subcategory')).to be_nil
    end

    it 'returns nil for blank input' do
      expect(presenter.parent_category_for('')).to be_nil
      expect(presenter.parent_category_for(nil)).to be_nil
    end
  end

  describe '#display_sidemenu?' do
    it 'returns true when there are multiple subcategories' do
      subcategories = { 'sub1' => [], 'sub2' => [] }
      expect(presenter.display_sidemenu?(subcategories)).to be true
    end

    it 'returns false when there is only one subcategory' do
      subcategories = { 'sub1' => [] }
      expect(presenter.display_sidemenu?(subcategories)).to be false
    end
  end

  describe '#subcategories_for_category' do
    it 'returns subcategories for a given category' do
      subcategories = presenter.subcategories_for_category('identite_entreprise')
      expect(subcategories).to include('market_information', 'identification')
    end

    it 'includes market_information first for identite_entreprise' do
      subcategories = presenter.subcategories_for_category('identite_entreprise')
      expect(subcategories.first).to eq('market_information')
    end

    it 'returns subcategories for other categories' do
      subcategories = presenter.subcategories_for_category('economic_capacities')
      expect(subcategories).to eq(['financial_capacity'])
    end

    it 'returns empty array for unknown category' do
      expect(presenter.subcategories_for_category('unknown_category')).to eq([])
    end

    it 'returns empty array for blank input' do
      expect(presenter.subcategories_for_category('')).to eq([])
      expect(presenter.subcategories_for_category(nil)).to eq([])
    end

    it 'orders subcategories consistently by ID order' do
      # Create attributes and test that ordering is consistent with ID order
      attr_z = create(:market_attribute,
        key: 'field_z',
        category_key: 'test_category',
        subcategory_key: 'z_subcategory',
        public_markets: [public_market])

      attr_a = create(:market_attribute,
        key: 'field_a',
        category_key: 'test_category',
        subcategory_key: 'a_subcategory',
        public_markets: [public_market])

      # Test that the order matches the ID order
      subcategories = presenter.subcategories_for_category('test_category')
      expected_order = [attr_z, attr_a].sort_by(&:id).map(&:subcategory_key)
      expect(subcategories).to eq(expected_order)
    end
  end

  describe 'constants' do
    it 'has correct initial wizard steps' do
      expect(described_class::INITIAL_WIZARD_STEPS).to eq(%i[api_data_recovery_status market_information])
    end

    it 'has correct final wizard step' do
      expect(described_class::FINAL_WIZARD_STEP).to eq(:summary)
    end

    it 'has correct market info parent category' do
      expect(described_class::MARKET_INFO_PARENT_CATEGORY).to eq('identite_entreprise')
    end
  end

  describe '#all_market_attributes ordering' do
    let(:ordered_market) { create(:public_market, :completed, editor:) }
    let(:ordered_application) { create(:market_application, public_market: ordered_market) }
    let(:ordered_presenter) { described_class.new(ordered_application) }

    it 'returns attributes sorted by position' do
      attr_last = create(:market_attribute, key: 'last', position: 3,
        category_key: 'cat', subcategory_key: 'sub', public_markets: [ordered_market])
      attr_first = create(:market_attribute, key: 'first', position: 1,
        category_key: 'cat', subcategory_key: 'sub', public_markets: [ordered_market])
      attr_middle = create(:market_attribute, key: 'middle', position: 2,
        category_key: 'cat', subcategory_key: 'sub', public_markets: [ordered_market])

      attributes = ordered_presenter.send(:all_market_attributes)

      expect(attributes).to eq([attr_first, attr_middle, attr_last])
    end
  end

  describe '#optional_market_attributes?' do
    context 'when there are optional market attributes' do
      before do
        create(:market_attribute,
          key: 'optional_field',
          mandatory: false,
          category_key: 'identite_entreprise',
          subcategory_key: 'identification',
          public_markets: [public_market])
      end

      it 'returns true' do
        expect(presenter.optional_market_attributes?).to be true
      end
    end

    context 'when all market attributes are mandatory' do
      let(:mandatory_market) { create(:public_market, :completed, editor:) }
      let(:mandatory_application) { create(:market_application, public_market: mandatory_market) }
      let(:mandatory_presenter) { described_class.new(mandatory_application) }

      before do
        create(:market_attribute,
          key: 'mandatory_field',
          mandatory: true,
          category_key: 'identite_entreprise',
          subcategory_key: 'identification',
          public_markets: [mandatory_market])
      end

      it 'returns false' do
        expect(mandatory_presenter.optional_market_attributes?).to be false
      end
    end

    context 'when there are no market attributes' do
      let(:empty_market) { create(:public_market, :completed, editor:) }
      let(:empty_application) { create(:market_application, public_market: empty_market) }
      let(:empty_presenter) { described_class.new(empty_application) }

      it 'returns false' do
        expect(empty_presenter.optional_market_attributes?).to be false
      end
    end
  end

  describe '#missing_mandatory_motifs_exclusion?' do
    let(:motifs_market) { create(:public_market, :completed, editor:) }
    let(:motifs_application) { create(:market_application, public_market: motifs_market) }
    let(:motifs_presenter) { described_class.new(motifs_application) }

    context 'when mandatory motifs_exclusion attribute has no data' do
      before do
        create(:market_attribute,
          key: 'motifs_exclusion_mandatory_field',
          mandatory: true,
          category_key: 'motifs_exclusion',
          subcategory_key: 'motifs_exclusion_fiscales',
          input_type: :file_upload,
          public_markets: [motifs_market])
      end

      it 'returns true' do
        expect(motifs_presenter.missing_mandatory_motifs_exclusion?).to be true
      end
    end

    context 'when mandatory motifs_exclusion attribute has data' do
      let!(:motifs_attr) do
        create(:market_attribute,
          key: 'motifs_exclusion_mandatory_field_with_data',
          mandatory: true,
          category_key: 'motifs_exclusion',
          subcategory_key: 'motifs_exclusion_fiscales',
          input_type: :file_upload,
          public_markets: [motifs_market])
      end

      before do
        response = MarketAttributeResponse::FileUpload.create!(
          market_application: motifs_application,
          market_attribute: motifs_attr
        )
        response.documents.attach(
          io: StringIO.new('test content'),
          filename: 'test.pdf',
          content_type: 'application/pdf'
        )
      end

      it 'returns false' do
        motifs_application.reload
        expect(motifs_presenter.missing_mandatory_motifs_exclusion?).to be false
      end
    end

    context 'when there are no mandatory motifs_exclusion attributes' do
      before do
        create(:market_attribute,
          key: 'optional_motifs_field',
          mandatory: false,
          category_key: 'motifs_exclusion',
          subcategory_key: 'motifs_exclusion_fiscales',
          public_markets: [motifs_market])
      end

      it 'returns false' do
        expect(motifs_presenter.missing_mandatory_motifs_exclusion?).to be false
      end
    end

    context 'when the mandatory motifs_exclusion attribute belongs to a lot type the candidate did not declare' do
      let!(:services_type) { MarketType.find_or_create_by!(code: 'services') }
      let!(:works_type) { MarketType.find_or_create_by!(code: 'works') }

      before do
        motifs_market.update!(market_type_codes: %w[works services])
        motifs_application.lots = [create(:lot, public_market: motifs_market, market_type: services_type)]
        create(:market_attribute,
          key: 'motifs_exclusion_works_only',
          mandatory: true,
          category_key: 'motifs_exclusion',
          subcategory_key: 'motifs_exclusion_fiscales',
          input_type: :file_upload,
          public_markets: [motifs_market],
          market_types: [works_type])
      end

      it 'returns false' do
        expect(motifs_presenter.missing_mandatory_motifs_exclusion?).to be false
      end
    end

    context 'when there are no motifs_exclusion attributes at all' do
      let(:no_motifs_market) { create(:public_market, :completed, editor:) }
      let(:no_motifs_application) { create(:market_application, public_market: no_motifs_market) }
      let(:no_motifs_presenter) { described_class.new(no_motifs_application) }

      before do
        create(:market_attribute,
          key: 'other_category_field',
          mandatory: true,
          category_key: 'identite_entreprise',
          subcategory_key: 'identification',
          public_markets: [no_motifs_market])
      end

      it 'returns false' do
        expect(no_motifs_presenter.missing_mandatory_motifs_exclusion?).to be false
      end
    end
  end

  describe '#total_fields_count' do
    it 'returns the number of market attributes' do
      expect(presenter.total_fields_count).to eq(3)
    end

    context 'with no market attributes' do
      let(:empty_market) { create(:public_market, :completed, editor:) }
      let(:empty_application) { create(:market_application, public_market: empty_market) }
      let(:empty_presenter) { described_class.new(empty_application) }

      it 'returns 0' do
        expect(empty_presenter.total_fields_count).to eq(0)
      end
    end
  end

  describe '#filled_fields_count' do
    context 'when no responses exist' do
      it 'returns 0' do
        expect(presenter.filled_fields_count).to eq(0)
      end
    end

    context 'when some responses have data' do
      before do
        MarketAttributeResponse::TextInput.create!(
          market_application:,
          market_attribute: identity_attr,
          value: { text: 'ACME Corp' }
        )
        market_application.reload
      end

      it 'counts only responses with data' do
        expect(presenter.filled_fields_count).to eq(1)
      end
    end

    context 'when a response exists but with blank value' do
      before do
        MarketAttributeResponse::TextInput.create!(
          market_application:,
          market_attribute: identity_attr,
          value: { text: '' }
        )
        market_application.reload
      end

      it 'does not count the response as filled' do
        expect(presenter.filled_fields_count).to eq(0)
      end
    end

    context 'when all responses have data' do
      before do
        [identity_attr, exclusion_attr, economic_attr].each do |attr|
          MarketAttributeResponse::TextInput.create!(
            market_application:,
            market_attribute: attr,
            value: { text: 'filled' }
          )
        end
        market_application.reload
      end

      it 'returns the total count' do
        expect(presenter.filled_fields_count).to eq(3)
      end
    end
  end

  describe '#mandatory_fields_complete?' do
    before do
      identity_attr.update!(mandatory: true)
      [exclusion_attr, economic_attr].each { |attribute| attribute.update!(mandatory: false) }
      MarketAttributeResponse::TextInput.create!(market_application:, market_attribute: identity_attr, value: { text: 'ACME Corp' })
      market_application.reload
    end

    it 'is true when every mandatory field is filled, even with optional fields left blank' do
      expect(presenter.mandatory_fields_complete?).to be true
      expect(presenter.fields_complete?).to be false
    end

    it 'is false while a mandatory field is blank' do
      exclusion_attr.update!(mandatory: true)

      expect(described_class.new(market_application.reload).mandatory_fields_complete?).to be false
    end
  end

  describe '#fields_complete?' do
    context 'when no fields exist' do
      let(:empty_market) { create(:public_market, :completed, editor:) }
      let(:empty_application) { create(:market_application, public_market: empty_market) }
      let(:empty_presenter) { described_class.new(empty_application) }

      it 'returns false' do
        expect(empty_presenter.fields_complete?).to be false
      end
    end

    context 'when some fields are filled' do
      before do
        MarketAttributeResponse::TextInput.create!(
          market_application:,
          market_attribute: identity_attr,
          value: { text: 'ACME Corp' }
        )
        market_application.reload
      end

      it 'returns false' do
        expect(presenter.fields_complete?).to be false
      end
    end

    context 'when all fields are filled' do
      before do
        [identity_attr, exclusion_attr, economic_attr].each do |attr|
          MarketAttributeResponse::TextInput.create!(
            market_application:,
            market_attribute: attr,
            value: { text: 'filled' }
          )
        end
        market_application.reload
      end

      it 'returns true' do
        expect(presenter.fields_complete?).to be true
      end
    end
  end

  describe '#fields_to_complete?' do
    def fill(attributes)
      attributes.each do |attr|
        MarketAttributeResponse::TextInput.create!(market_application:, market_attribute: attr, value: { text: 'filled' })
      end
      market_application.reload
    end

    it 'is true when a field has no response yet' do
      fill([identity_attr, exclusion_attr])

      expect(presenter.fields_to_complete?).to be true
    end

    it 'is true when a field was saved blank' do
      fill([identity_attr, exclusion_attr])
      MarketAttributeResponse::TextInput.create!(market_application:, market_attribute: economic_attr, value: { text: '' })
      market_application.reload

      expect(presenter.fields_to_complete?).to be true
    end

    it 'is false when every field is filled' do
      fill([identity_attr, exclusion_attr, economic_attr])

      expect(presenter.fields_to_complete?).to be false
    end

    it 'ignores fields retrieved automatically, which the candidate cannot fill' do
      fill([identity_attr, exclusion_attr])
      MarketAttributeResponse::TextInput.create!(market_application:, market_attribute: economic_attr, source: :auto, value: {})
      market_application.reload

      expect(presenter.fields_to_complete?).to be false
    end

    it 'ignores hidden fields' do
      fill([identity_attr, exclusion_attr])
      MarketAttributeResponse::TextInput.create!(market_application:, market_attribute: economic_attr, hidden: true, value: {})
      market_application.reload

      expect(presenter.fields_to_complete?).to be false
    end

    context 'with yearly figures' do
      before { fill([identity_attr, exclusion_attr]) }

      def save_effectifs(value, source: :manual)
        MarketAttributeResponse::CapaciteEconomiqueFinanciereEffectifsMoyensAnnuels.create!(
          market_application:, market_attribute: economic_attr, source:, value:
        )
        market_application.reload
      end

      def save_chiffre_affaires(value, source: :manual)
        MarketAttributeResponse::CapaciteEconomiqueFinanciereChiffreAffairesGlobalAnnuel.create!(
          market_application:, market_attribute: economic_attr, source:, value:
        )
        market_application.reload
      end

      def empty_year
        { 'year' => nil, 'average_staff' => nil, 'management_staff' => nil }
      end

      def full_year(year)
        { 'year' => year, 'average_staff' => 10, 'management_staff' => 2 }
      end

      it 'is true when the workforce form was saved with every box empty' do
        save_effectifs({ 'year_1' => empty_year, 'year_2' => empty_year, 'year_3' => empty_year })

        expect(presenter.fields_to_complete?).to be true
      end

      it 'keeps counting the workforce saved empty as filled in the progress counter' do
        save_effectifs({ 'year_1' => empty_year, 'year_2' => empty_year, 'year_3' => empty_year })

        expect(presenter.filled_fields_count).to eq(3)
      end

      it 'is true when a year of workforce is only partly filled' do
        save_effectifs({ 'year_1' => full_year(2025), 'year_2' => { 'year' => 2024, 'average_staff' => 8, 'management_staff' => nil } })

        expect(presenter.fields_to_complete?).to be true
      end

      it 'is false when every year started is fully filled, even if other years are left empty' do
        save_effectifs({ 'year_1' => full_year(2025), 'year_2' => empty_year, 'year_3' => empty_year })

        expect(presenter.fields_to_complete?).to be false
      end

      it 'is true when the turnover form was saved with every box empty' do
        empty = { 'turnover' => nil, 'market_percentage' => nil, 'fiscal_year_end' => nil }
        save_chiffre_affaires({ 'year_1' => empty, 'year_2' => empty, 'year_3' => empty })

        expect(presenter.fields_to_complete?).to be true
      end

      it 'is true when the turnover came from the API but the candidate still has to give the market share' do
        save_chiffre_affaires(
          {
            'year_1' => { 'turnover' => 500_000, 'market_percentage' => nil, 'fiscal_year_end' => '2024-12-31' },
            '_api_fields' => { 'year_1' => %w[turnover fiscal_year_end] }
          },
          source: :auto
        )

        expect(presenter.fields_to_complete?).to be true
      end

      it 'is true when the API found no fiscal year, leaving the turnover to the candidate' do
        empty = { 'turnover' => nil, 'market_percentage' => nil, 'fiscal_year_end' => nil }
        save_chiffre_affaires(
          { 'year_1' => empty, 'year_2' => empty, 'year_3' => empty, '_api_fields' => {} },
          source: :auto
        )

        expect(presenter.fields_to_complete?).to be true
      end

      it 'is false when the candidate completed the turnover the API provided' do
        save_chiffre_affaires(
          {
            'year_1' => { 'turnover' => 500_000, 'market_percentage' => 40, 'fiscal_year_end' => '2024-12-31' },
            '_api_fields' => { 'year_1' => %w[turnover fiscal_year_end] }
          },
          source: :auto
        )

        expect(presenter.fields_to_complete?).to be false
      end
    end

    it 'is false when the candidate presented the people involved with a file only' do
      fill([identity_attr, exclusion_attr])
      response = MarketAttributeResponse::PresentationIntervenants.new(
        market_application:, market_attribute: economic_attr, source: :manual, value: {}
      )
      response.documents.attach(io: StringIO.new('cv'), filename: 'equipe.pdf', content_type: 'application/pdf')
      response.save!
      market_application.reload

      expect(presenter.fields_to_complete?).to be false
    end

    context 'when the market has no field' do
      let(:empty_market) { create(:public_market, :completed, editor:) }

      it 'is false' do
        empty_application = create(:market_application, public_market: empty_market)

        expect(described_class.new(empty_application).fields_to_complete?).to be false
      end
    end
  end

  describe '#response_component_class' do
    it 'returns the component class when it exists' do
      response = presenter.market_attribute_response_for(identity_attr)
      allow(response).to receive(:type).and_return('FileUpload')

      expect(presenter.response_component_class(response)).to eq(MarketAttributeResponse::FileUploadComponent)
    end

    it 'returns nil when the component class does not exist' do
      response = presenter.market_attribute_response_for(identity_attr)
      allow(response).to receive(:type).and_return('NonExistent')

      result = presenter.response_component_class(response)

      expect(result).to be_nil
    end

    it 'returns nil when response is nil' do
      expect(presenter.response_component_class(nil)).to be_nil
    end

    it 'returns nil when response type is blank' do
      response = presenter.market_attribute_response_for(identity_attr)
      allow(response).to receive(:type).and_return('')

      expect(presenter.response_component_class(response)).to be_nil
    end
  end

  describe 'with soft-deleted market attributes' do
    let(:active_attribute) do
      create(:market_attribute,
        key: 'active_field',
        category_key: 'identite_entreprise',
        subcategory_key: 'identification',
        deleted_at: nil)
    end

    let(:soft_deleted_attribute) do
      create(:market_attribute,
        key: 'deleted_field',
        category_key: 'identite_entreprise',
        subcategory_key: 'identification',
        deleted_at: 1.day.ago)
    end

    let(:public_market_with_soft_deleted) do
      create(:public_market, :completed, editor:).tap do |pm|
        pm.market_attributes << [active_attribute, soft_deleted_attribute]
      end
    end

    let(:market_application) { create(:market_application, public_market: public_market_with_soft_deleted) }
    let(:presenter) { described_class.new(market_application) }

    it 'includes soft-deleted attributes in all_market_attributes' do
      attributes = presenter.send(:all_market_attributes)

      expect(attributes).to include(active_attribute)
      expect(attributes).to include(soft_deleted_attribute)
    end

    it 'includes soft-deleted attributes in fields structure' do
      fields = presenter.fields_by_category_and_subcategory

      all_field_keys = fields.values.flat_map(&:values).flatten

      expect(all_field_keys).to include(active_attribute.key)
      expect(all_field_keys).to include(soft_deleted_attribute.key)
    end

    it 'creates responses for both active and soft-deleted attributes' do
      response_for_active = presenter.market_attribute_response_for(active_attribute)
      response_for_deleted = presenter.market_attribute_response_for(soft_deleted_attribute)

      expect(response_for_active).to be_present
      expect(response_for_deleted).to be_present
    end
  end

  describe 'multi-type lot methods' do
    let(:works_type)    { MarketType.find_or_create_by!(code: 'works') }
    let(:services_type) { MarketType.find_or_create_by!(code: 'services') }

    let(:multi_type_market) do
      works_type
      services_type
      create(:public_market, :completed, editor:).tap do |pm|
        pm.market_type_codes = %w[works services]
        pm.save!
      end
    end

    let!(:common_attr) do
      create(:market_attribute,
        key: 'common_field',
        category_key: 'common_cat',
        subcategory_key: 'common_sub',
        public_markets: [multi_type_market],
        market_types: [works_type, services_type])
    end

    let!(:works_attr) do
      create(:market_attribute,
        key: 'works_field',
        category_key: 'works_cat',
        subcategory_key: 'works_sub',
        public_markets: [multi_type_market],
        market_types: [works_type])
    end

    let!(:services_attr) do
      create(:market_attribute,
        key: 'services_field',
        category_key: 'services_cat',
        subcategory_key: 'services_sub',
        public_markets: [multi_type_market],
        market_types: [services_type])
    end

    let(:lot_works)    { create(:lot, public_market: multi_type_market, market_type: works_type) }
    let(:lot_services) { create(:lot, public_market: multi_type_market, market_type: services_type) }

    let(:multi_application) do
      app = create(:market_application, public_market: multi_type_market)
      app.lots = [lot_works, lot_services]
      app
    end

    subject(:multi_presenter) { described_class.new(multi_application) }

    describe '#multi_type_selected_lots?' do
      it 'returns true when selected lots have different types' do
        expect(multi_presenter.multi_type_selected_lots?).to be true
      end

      it 'returns false when only one lot type is selected' do
        single_app = create(:market_application, public_market: multi_type_market)
        single_app.lots = [lot_works]
        presenter = described_class.new(single_app)
        expect(presenter.multi_type_selected_lots?).to be false
      end
    end

    describe 'filtering attributes by declared lot types' do
      let(:services_application) do
        app = create(:market_application, public_market: multi_type_market)
        app.lots = [lot_services]
        app
      end

      let(:services_presenter) { described_class.new(services_application) }

      it 'hides the attributes of lot types the candidate did not declare' do
        fields = services_presenter.fields_by_category_and_subcategory

        expect(fields.keys).to include('services_cat')
        expect(fields.keys).not_to include('works_cat')
      end

      it 'keeps the attributes shared with a declared lot type' do
        expect(services_presenter.responses_for_category('common_cat').map(&:market_attribute))
          .to contain_exactly(common_attr)
      end

      it 'removes the steps of lot types the candidate did not declare' do
        expect(services_presenter.wizard_steps).to include(:services_sub)
        expect(services_presenter.wizard_steps).not_to include(:works_sub)
      end

      it 'ignores optional attributes of lot types the candidate did not declare' do
        works_attr.update!(mandatory: false)
        services_attr.update!(mandatory: true)
        common_attr.update!(mandatory: true)

        expect(services_presenter.optional_market_attributes?).to be false
      end

      it 'keeps every attribute when lots of each type are declared' do
        expect(multi_presenter.fields_by_category_and_subcategory.keys)
          .to include('common_cat', 'works_cat', 'services_cat')
      end
    end

    describe '#lots_by_effective_type' do
      it 'groups selected lots by their effective market type' do
        result = multi_presenter.lots_by_effective_type
        expect(result.keys).to contain_exactly(works_type, services_type)
        expect(result[works_type]).to contain_exactly(lot_works)
        expect(result[services_type]).to contain_exactly(lot_services)
      end
    end

    describe '#lots_by_type_sorted' do
      it 'groups all public market lots by effective type' do
        result = multi_presenter.lots_by_type_sorted
        expect(result.keys).to include(works_type, services_type)
      end
    end

    describe 'lots shown on the market information page' do
      let(:single_application) do
        create(:market_application, public_market: multi_type_market, lots: [lot_works]).tap { lot_services }
      end
      let(:single_presenter) { described_class.new(single_application) }
      let(:works_label) { single_presenter.lot_display_label(lot_works) }
      let(:services_label) { single_presenter.lot_display_label(lot_services) }
      let(:works_item) { { label: works_label, name: lot_works.name } }
      let(:services_item) { { label: services_label, name: lot_services.name } }

      it 'lists every lot of the consultation and only the lots the candidate applies to' do
        expect(single_presenter.consultation_lot_labels).to eq([works_label, services_label])
        expect(single_presenter.application_lot_items).to eq([works_item])
      end

      it 'keeps both lists when the platform transmitted the lots' do
        single_application.update!(lots_locked: true)

        expect(single_presenter.consultation_lot_labels).to eq([works_label, services_label])
        expect(single_presenter.application_lot_items).to eq([works_item])
      end

      it 'keeps both lists when the candidate applies to every lot' do
        single_application.lots << lot_services

        expect(single_presenter.application_lot_items).to eq([works_item, services_item])
      end

      context 'when the candidate is a co_traitant of a grouping' do
        let(:mandataire_application) do
          create(:market_application, public_market: multi_type_market, application_mode: :groupement, lots: [lot_works, lot_services])
        end
        let(:co_traitant_application) do
          create(:market_application, public_market: multi_type_market, application_mode: :groupement)
        end
        let(:co_traitant_presenter) { described_class.new(co_traitant_application) }

        before { allow(SiretValidator).to receive(:valid?).and_return(true) }

        def join_grouping(legal_type)
          grouping = create(:grouping, public_market: multi_type_market, mandataire_market_application: mandataire_application, legal_type:)
          create(:grouping_member, :co_traitant, grouping:, market_application: co_traitant_application)
        end

        it 'lists only the lots of the co_traitant in a conjoint grouping' do
          join_grouping(:conjoint)
          co_traitant_application.lots << lot_services

          expect(co_traitant_presenter.application_lot_items).to eq([services_item])
        end

        it 'lists the lots of the mandataire in a solidaire grouping' do
          join_grouping(:solidaire)

          expect(co_traitant_presenter.application_lot_items).to eq([works_item, services_item])
        end
      end
    end

    describe '#scopes_for_attribute' do
      it 'returns [:commun] for an attribute shared across all selected lot types' do
        expect(multi_presenter.scopes_for_attribute(common_attr)).to eq([:commun])
      end

      it 'returns [:works] for a works-specific attribute' do
        expect(multi_presenter.scopes_for_attribute(works_attr)).to eq([:works])
      end

      it 'returns [:services] for a services-specific attribute' do
        expect(multi_presenter.scopes_for_attribute(services_attr)).to eq([:services])
      end

      it 'returns [] when the application is not multi-type' do
        single_app = create(:market_application, public_market: multi_type_market)
        single_app.lots = [lot_works]
        single_presenter = described_class.new(single_app)
        expect(single_presenter.scopes_for_attribute(common_attr)).to eq([])
      end
    end

    describe '#legend_scopes' do
      it 'lists every scope shown on the attributes of the application' do
        expect(multi_presenter.legend_scopes).to contain_exactly(:commun, :works, :services)
      end

      it 'omits a scope no attribute shows' do
        services_attr.destroy!

        expect(multi_presenter.legend_scopes).to contain_exactly(:commun, :works)
      end

      it 'is empty when the application is not multi-type' do
        single_app = create(:market_application, public_market: multi_type_market)
        single_app.lots = [lot_works]

        expect(described_class.new(single_app).legend_scopes).to be_empty
      end
    end
  end
end
