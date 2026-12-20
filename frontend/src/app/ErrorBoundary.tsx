import { Component, type ReactNode } from 'react';
import { Btn } from '../components/ui';
import { useLang } from '../i18n';

function Fallback() {
  const { t } = useLang();
  return (
    <div className="tw-mx-auto tw-max-w-5xl tw-space-y-4 tw-p-8 tw-text-center">
      <h1 className="tw-text-xl tw-font-medium">{t('This page stopped working')}</h1>
      <p>{t('Not for emergencies. In an emergency, call 123.')}</p>
      <Btn onClick={() => window.location.reload()}>{t('Reload the page')}</Btn>
    </div>
  );
}

/** Keeps a failure on one page from blanking the whole app. */
export class ErrorBoundary extends Component<{ children: ReactNode }, { failed: boolean }> {
  state = { failed: false };
  static getDerivedStateFromError() {
    return { failed: true };
  }
  render() {
    return this.state.failed ? <Fallback /> : this.props.children;
  }
}
